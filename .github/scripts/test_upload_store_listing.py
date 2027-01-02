"""python -m unittest discover -s .github/scripts

Google'a bağlanmaz; Play'in davranışını bellekte taklit eder.
"""
import copy
import hashlib
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import upload_store_listing as store  # noqa: E402


class Call:
    def __init__(self, run):
        self.run = run

    def execute(self, num_retries=0):
        return self.run()


class FakePlay:
    """Taslak (edit) üzerinde çalışır; yalnızca commit canlıya yansır."""

    def __init__(self, reject_review=False):
        self.live = {"listings": {}, "images": {}}
        self.draft = None
        self.calls = []
        self.reject_review = reject_review
        self.counter = 0

    def edits(self):
        return self

    def insert(self, packageName, body):
        def run():
            self.draft = copy.deepcopy(self.live)
            return {"id": "e1"}
        return Call(run)

    def commit(self, packageName, editId, changesNotSentForReview=False):
        def run():
            if self.reject_review and not changesNotSentForReview:
                response = type("R", (dict,), {"status": 400, "reason": "Bad Request"})()
                raise store.HttpError(response, b'{"error":{"message":"set changesNotSentForReview"}}')
            self.live, self.draft = self.draft, None
            self.calls.append("commit")
        return Call(run)

    def delete(self, packageName, editId):
        return Call(lambda: setattr(self, "draft", None))

    def listings(self):
        play = self

        class Listings:
            def list(self, packageName, editId):
                return Call(lambda: {"listings": list(play.draft["listings"].values())})

            def patch(self, packageName, editId, language, body):
                return Call(lambda: (play.calls.append(("text", language)),
                                     play.draft["listings"][language].update(body)))

            def update(self, packageName, editId, language, body):
                return Call(lambda: (play.calls.append(("text", language)),
                                     play.draft["listings"].update({language: dict(body)})))
        return Listings()

    def images(self):
        play = self

        class Images:
            def key(self, language, image_type):
                return play.draft["images"].setdefault((language, image_type), [])

            def list(self, packageName, editId, language, imageType):
                return Call(lambda: {"images": list(self.key(language, imageType))})

            def delete(self, packageName, editId, language, imageType, imageId):
                def run():
                    items = self.key(language, imageType)
                    items[:] = [i for i in items if i["id"] != imageId]
                return Call(run)

            def upload(self, packageName, editId, language, imageType, media_body):
                def run():
                    data = media_body.getbytes(0, media_body.size())
                    play.counter += 1
                    image = {"id": str(play.counter), "sha256": hashlib.sha256(data).hexdigest()}
                    self.key(language, imageType).append(image)
                    play.calls.append(("image", language, imageType))
                    return {"image": image}
                return Call(run)
        return Images()


class SyncTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.paths = []
        for i in range(8):
            path = Path(tmp.name) / f"{i + 1}.png"
            path.write_bytes(b"shot%d" % i)
            self.paths.append(path)
        self.banner = Path(tmp.name) / "feature_graphic.png"
        self.banner.write_bytes(b"banner")
        self.listings = {
            lang: {"title": f"T {lang}", "shortDescription": "S", "fullDescription": "F\nG"}
            for lang in ("tr-TR", "en-US")
        }
        self.images = {
            lang: {"featureGraphic": [self.banner], "phoneScreenshots": self.paths} for lang in self.listings
        }
        self.play = FakePlay()

    def sync(self, publish=True, play=None):
        return store.sync(play or self.play, "p", self.listings, self.images, publish)

    def live_hashes(self, lang="tr-TR"):
        return [i["sha256"] for i in self.play.live["images"][(lang, "phoneScreenshots")]]

    def test_first_publish_then_nothing_to_do(self):
        self.assertEqual(len(self.sync()), 6)
        self.assertEqual(self.live_hashes(), [store.sha256(p) for p in self.paths])
        self.play.calls.clear()
        self.assertEqual(self.sync(), [])
        self.assertEqual(self.play.calls, [])

    def test_preview_changes_nothing(self):
        before = copy.deepcopy(self.play.live)
        self.assertEqual(len(self.sync(publish=False)), 6)
        self.assertEqual(self.play.live, before)
        self.assertEqual(self.play.calls, [])
        self.assertIsNone(self.play.draft)

    def test_changed_text_sends_only_that_language_and_keeps_video(self):
        self.sync()
        self.play.live["listings"]["tr-TR"]["video"] = "v"
        self.play.calls.clear()
        self.listings["tr-TR"]["title"] = "Yeni"
        self.assertEqual(self.sync(), ["tr-TR: metin (ad)"])
        self.assertEqual(self.play.calls, [("text", "tr-TR"), "commit"])
        self.assertEqual(self.play.live["listings"]["tr-TR"]["video"], "v")

    def test_changed_screenshot_keeps_order(self):
        self.sync()
        first = self.play.live["images"][("tr-TR", "phoneScreenshots")][0]["id"]
        self.paths[5].write_bytes(b"new")
        self.play.calls.clear()
        self.sync()
        self.assertEqual(self.live_hashes(), [store.sha256(p) for p in self.paths])
        self.assertEqual(self.play.live["images"][("tr-TR", "phoneScreenshots")][0]["id"], first)
        self.assertEqual(self.play.calls.count(("image", "tr-TR", "phoneScreenshots")), 3)

    def test_line_endings_are_not_a_change(self):
        self.sync()
        self.play.live["listings"]["tr-TR"]["fullDescription"] = "F \r\nG\r\n"
        self.assertEqual(self.sync(), [])

    def test_failure_leaves_live_listing_untouched(self):
        self.sync()
        before = copy.deepcopy(self.play.live)
        self.paths[0].write_bytes(b"new")
        original, count = self.play.images, [0]

        def failing():
            images = original()
            upload = images.upload

            def maybe(**kw):
                count[0] += 1
                if count[0] == 3:
                    raise RuntimeError("ağ koptu")
                return upload(**kw)
            images.upload = maybe
            return images
        self.play.images = failing
        with self.assertRaises(RuntimeError):
            self.sync()
        self.assertEqual(self.play.live, before)
        self.assertIsNone(self.play.draft)

    def test_retries_commit_when_review_must_be_manual(self):
        play = FakePlay(reject_review=True)
        self.sync(play=play)
        self.assertIn("commit", play.calls)


class RepositoryFilesTest(unittest.TestCase):
    def test_emoji_counts_twice_like_on_play(self):
        self.assertEqual(store.play_length("a🌍"), 3)

    def test_store_files_are_valid(self):
        listings = store.parse_listing(store.STORE / "store_listing.txt")
        images = store.find_images(store.STORE / "images")
        self.assertEqual(set(listings), {locale for _, locale in store.LANGUAGES.values()})
        self.assertLessEqual(set(images), set(listings))
        for fields in listings.values():
            self.assertFalse(fields["fullDescription"].endswith("-"))


if __name__ == "__main__":
    unittest.main()
