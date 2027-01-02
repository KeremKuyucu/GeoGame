# Supabase Backend Schema & Setup

GeoGame uses **Supabase** for Google OAuth authentication, offline-first score syncing, player statistics, global leaderboards, and in-app feedback.

> [!NOTE]
> The SQL below contains **only** the tables, views, triggers, and Row Level Security (RLS) policies required by **GeoGame**. Configure your own project credentials in [`lib/config/supabase_config.dart`](../lib/config/supabase_config.dart).

---

## 🏗️ Architecture Overview

```mermaid
flowchart LR
    App["Flutter App (Offline Queue)"] -->|"Batch Upsert (question_id)"| QL[("question_logs")]
    QL -->|"Statement Trigger<br/>process_question_stats_batch()"| GP[("geogame_players")]
    QL -->|"Statement Trigger"| GMS[("geogame_mode_stats")]
    QL -->|"Statement Trigger"| GCS[("geogame_country_stats")]
    Auth["auth.users (Google OAuth)"] -->|"Auth Triggers"| Prof[("profiles")]
    GP & GMS & Prof --> LB["View: leaderboard_v2"]
    GP & GMS & GCS & Prof --> UPD["View: user_profile_detail"]
    App -->|"SELECT (Top 100)"| LB
    App -->|"SELECT (Own UID)"| UPD
    App -->|"INSERT"| FB[("feedbacks")]
    App <-->|"SELECT + UPSERT (Own UID)"| DP[("geogame_daily_progress")]
```

### How Data Flows
1. **Authentication:** Signing in with Google creates/updates a row in `auth.users`, which triggers `handle_new_user()` / `handle_user_update()` to sync `full_name` and `avatar_url` into `public.profiles`.
2. **Offline-First Sync (`GameLogService`):** Answered questions are queued locally in `SharedPreferences` and batch-upserted into `public.question_logs` (`onConflict: 'question_id', ignoreDuplicates: true`).
3. **Automatic Aggregation:** A statement-level `AFTER INSERT` trigger (`trg_question_logs_batch_stats`) aggregates each inserted batch directly into `geogame_players`, `geogame_mode_stats`, and `geogame_country_stats`.
4. **Views (`security_invoker = 'on'`):**
   * `leaderboard_v2` — Powers the Global Leaderboard (`LeaderboardController`, top 100 by rank).
   * `user_profile_detail` — Powers the Player Profile & Country Mastery stats (`ProfilesController`).
5. **Daily Challenge (`DailyChallengeService`):** Answers and the day streak live on the device and work offline. When signed in, the device row is merged with the player's row in `public.geogame_daily_progress` (on app start, sign-in, resume, and when the daily game is finished or left) and the result is written back.
6. **Streak reminder (`DailyReminderService`, Android):** When a streak is running, one notification is set for 20:00. Before showing it, `DailyReminderWorker` calls `geogame_daily_finished` with the player's `check_key` and stays silent if the day was finished on another device. Guests and offline phones rely on the local record.
7. **Feedback (`FeedbackDialog`):** Authenticated users can insert bug reports and suggestions into `public.feedbacks`. The type is prefixed to `sebep` (`[Hata]` / `[Öneri]`), and app version, platform and language are appended to `message`.

---

## 📋 Tables & Views Summary

| Object | Type | Purpose | Client Access (RLS) |
| :--- | :--- | :--- | :--- |
| `profiles` | Table | User display name & avatar synced from `auth.users` | Public `SELECT` |
| `countries` | Table | Reference table (`cca3`, `continent`) for FK integrity | Internal / FK reference |
| `question_logs` | Table | Raw answered question records (idempotent via `question_id`) | Authenticated `SELECT`, `INSERT`, `UPDATE` (own rows) |
| `geogame_players` | Table | Per-player total score, correct & wrong counts | Public `SELECT` (writes via `SECURITY DEFINER` trigger) |
| `geogame_mode_stats` | Table | Per-player, per-mode stats (`flag`, `capital`, `distance`, etc.) | Public `SELECT` (writes via `SECURITY DEFINER` trigger) |
| `geogame_country_stats` | Table | Per-player, per-country (`cca3`) stats | Authenticated `SELECT` (own rows) |
| `geogame_daily_progress` | Table | Per-player Daily Challenge answers (last 60 days) and day streak | Authenticated `SELECT`, `INSERT`, `UPDATE` (own row) |
| `feedbacks` | Table | In-app bug reports and suggestions | Authenticated `INSERT` (own `user_id`) |
| `leaderboard_v2` | View | Global ranked leaderboard with per-mode JSONB stats | Public `SELECT` (`security_invoker`) |
| `user_profile_detail` | View | Full player profile including `modes` & `country_stats` JSONB | Own profile `SELECT` (`security_invoker`) |

---

## 🛠️ Full SQL Schema

Run the following SQL in your Supabase **SQL Editor** to set up a fresh GeoGame backend.

### 1. Tables

```sql
-- User profiles synced from auth.users
CREATE TABLE IF NOT EXISTS public.profiles (
    uid uuid NOT NULL PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name text,
    avatar_url text,
    created_at timestamp with time zone DEFAULT now()
);

-- Country reference table (populate cca3 & continent from assets/countries.json)
CREATE TABLE IF NOT EXISTS public.countries (
    cca3 text NOT NULL PRIMARY KEY,
    continent text NOT NULL
);

-- Raw answered question logs (batch-synced from client)
CREATE TABLE IF NOT EXISTS public.question_logs (
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    game_type text NOT NULL,
    question_id uuid NOT NULL PRIMARY KEY,
    options text[] DEFAULT '{}'::text[] NOT NULL,
    correct_answer character(3) NOT NULL REFERENCES public.countries(cca3) ON UPDATE CASCADE ON DELETE RESTRICT,
    wrong_count smallint DEFAULT 0 NOT NULL,
    score_earned smallint DEFAULT 0 NOT NULL,
    played_at timestamp with time zone DEFAULT now() NOT NULL
);

-- Aggregated player totals
CREATE TABLE IF NOT EXISTS public.geogame_players (
    user_id uuid NOT NULL PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    total_score integer DEFAULT 0 NOT NULL,
    total_correct integer DEFAULT 0 NOT NULL,
    total_wrong integer DEFAULT 0 NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

-- Aggregated stats per game mode
CREATE TABLE IF NOT EXISTS public.geogame_mode_stats (
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    mode text NOT NULL,
    correct_count integer DEFAULT 0,
    wrong_count integer DEFAULT 0,
    score integer DEFAULT 0,
    updated_at timestamp with time zone DEFAULT now(),
    PRIMARY KEY (user_id, mode)
);

-- Aggregated stats per country
CREATE TABLE IF NOT EXISTS public.geogame_country_stats (
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    cca3 character(3) NOT NULL REFERENCES public.countries(cca3) ON UPDATE CASCADE ON DELETE RESTRICT,
    correct_count integer DEFAULT 0 NOT NULL,
    wrong_count integer DEFAULT 0 NOT NULL,
    score integer DEFAULT 0 NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    PRIMARY KEY (user_id, cca3)
);

-- Daily Challenge answers and day streak (merged on the client)
CREATE TABLE IF NOT EXISTS public.geogame_daily_progress (
    user_id uuid NOT NULL PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    days jsonb DEFAULT '{}'::jsonb NOT NULL CHECK (jsonb_typeof(days) = 'object' AND length(days::text) <= 8192),
    streak integer DEFAULT 0 NOT NULL CHECK (streak >= 0),
    streak_day date,
    best_streak integer DEFAULT 0 NOT NULL CHECK (best_streak >= streak),
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    check_key uuid DEFAULT gen_random_uuid() NOT NULL UNIQUE -- lets the evening reminder ask without a session
);

-- In-app feedback submissions
CREATE TABLE IF NOT EXISTS public.feedbacks (
    id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    sebep text NOT NULL,
    message text NOT NULL,
    isim text,
    user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
    "Status" boolean,
    "App" text
);
```

### 2. Indexes

```sql
CREATE INDEX IF NOT EXISTS idx_geogame_players_score_desc
    ON public.geogame_players USING btree (total_score DESC);

CREATE INDEX IF NOT EXISTS idx_geogame_country_stats_cca3
    ON public.geogame_country_stats USING btree (cca3);

CREATE INDEX IF NOT EXISTS idx_question_logs_correct_answer
    ON public.question_logs USING btree (correct_answer);

CREATE INDEX IF NOT EXISTS idx_question_logs_game_type
    ON public.question_logs USING btree (user_id, game_type);

CREATE INDEX IF NOT EXISTS idx_question_logs_played_at
    ON public.question_logs USING btree (user_id, played_at);
```

### 3. Views

```sql
CREATE OR REPLACE VIEW public.leaderboard_v2 WITH (security_invoker = 'on') AS
WITH top_players AS (
    SELECT
        gp.user_id,
        gp.total_score,
        row_number() OVER (ORDER BY gp.total_score DESC) AS rank
    FROM public.geogame_players gp
),
player_modes AS (
    SELECT
        ms.user_id,
        jsonb_object_agg(
            ms.mode,
            jsonb_build_object(
                'score', ms.score,
                'correct', ms.correct_count,
                'wrong', ms.wrong_count
            )
        ) AS modes
    FROM public.geogame_mode_stats ms
    GROUP BY ms.user_id
)
SELECT
    tp.rank,
    p.uid,
    COALESCE(p.full_name, 'Anonymous Player'::text) AS full_name,
    p.avatar_url,
    COALESCE(pm.modes, '{}'::jsonb) AS modes,
    tp.total_score
FROM top_players tp
JOIN public.profiles p ON p.uid = tp.user_id
LEFT JOIN player_modes pm ON pm.user_id = tp.user_id;

CREATE OR REPLACE VIEW public.user_profile_detail WITH (security_invoker = 'on') AS
SELECT
    p.uid,
    COALESCE(p.full_name, 'Anonymous Player'::text) AS full_name,
    p.avatar_url,
    COALESCE(gp.total_score, 0) AS total_score,
    COALESCE(gp.total_correct, 0) AS total_correct,
    COALESCE(gp.total_wrong, 0) AS total_wrong,
    COALESCE((
        SELECT jsonb_object_agg(
            ms.mode,
            jsonb_build_object(
                'score', ms.score,
                'correct', ms.correct_count,
                'wrong', ms.wrong_count
            )
        )
        FROM public.geogame_mode_stats ms
        WHERE ms.user_id = p.uid
    ), '{}'::jsonb) AS modes,
    COALESCE((
        SELECT jsonb_object_agg(
            cs.cca3,
            jsonb_build_object(
                'score', cs.score,
                'correct', cs.correct_count,
                'wrong', cs.wrong_count
            )
        )
        FROM public.geogame_country_stats cs
        WHERE cs.user_id = p.uid
    ), '{}'::jsonb) AS country_stats
FROM public.profiles p
LEFT JOIN public.geogame_players gp ON gp.user_id = p.uid;
```

### 4. Functions & Triggers

```sql
-- Sync new auth.users records to public.profiles
CREATE OR REPLACE FUNCTION public.handle_new_user() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
AS $$
BEGIN
  INSERT INTO public.profiles (uid, full_name, avatar_url)
  VALUES (
    NEW.id,
    NEW.raw_user_meta_data->>'full_name',
    NEW.raw_user_meta_data->>'avatar_url'
  );
  RETURN NEW;
END;
$$;

-- Sync auth.users metadata updates to public.profiles
CREATE OR REPLACE FUNCTION public.handle_user_update() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
AS $$
BEGIN
  UPDATE public.profiles
  SET
    full_name = COALESCE(NEW.raw_user_meta_data->>'full_name', full_name),
    avatar_url = COALESCE(NEW.raw_user_meta_data->>'avatar_url', avatar_url)
  WHERE uid = NEW.id;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

CREATE OR REPLACE TRIGGER on_auth_user_updated
    AFTER UPDATE ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_user_update();

-- Batch-aggregate inserted question_logs into stats tables
CREATE OR REPLACE FUNCTION public.process_question_stats_batch() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
AS $$
BEGIN
  -- 1. Mode stats batch upsert
  INSERT INTO public.geogame_mode_stats (
    user_id, mode, correct_count, wrong_count, score, updated_at
  )
  SELECT
    user_id,
    game_type AS mode,
    count(*)::integer AS correct_count,
    sum(coalesce(wrong_count, 0))::integer AS wrong_count,
    sum(coalesce(score_earned, 0))::integer AS score,
    now()
  FROM new_rows
  GROUP BY user_id, game_type
  ON CONFLICT (user_id, mode)
  DO UPDATE SET
    correct_count = geogame_mode_stats.correct_count + excluded.correct_count,
    wrong_count   = geogame_mode_stats.wrong_count + excluded.wrong_count,
    score         = geogame_mode_stats.score + excluded.score,
    updated_at    = now();

  -- 2. Country stats batch upsert
  INSERT INTO public.geogame_country_stats (
    user_id, cca3, correct_count, wrong_count, score, updated_at
  )
  SELECT
    user_id,
    correct_answer AS cca3,
    count(*)::integer AS correct_count,
    sum(coalesce(wrong_count, 0))::integer AS wrong_count,
    sum(coalesce(score_earned, 0))::integer AS score,
    now()
  FROM new_rows
  GROUP BY user_id, correct_answer
  ON CONFLICT (user_id, cca3)
  DO UPDATE SET
    correct_count = geogame_country_stats.correct_count + excluded.correct_count,
    wrong_count   = geogame_country_stats.wrong_count + excluded.wrong_count,
    score         = geogame_country_stats.score + excluded.score,
    updated_at    = now();

  -- 3. Player totals batch upsert
  INSERT INTO public.geogame_players (
    user_id, total_score, total_correct, total_wrong, updated_at
  )
  SELECT
    user_id,
    sum(coalesce(score_earned, 0))::integer AS total_score,
    count(*)::integer AS total_correct,
    sum(coalesce(wrong_count, 0))::integer AS total_wrong,
    now()
  FROM new_rows
  GROUP BY user_id
  ON CONFLICT (user_id)
  DO UPDATE SET
    total_score   = geogame_players.total_score + excluded.total_score,
    total_correct = geogame_players.total_correct + excluded.total_correct,
    total_wrong   = geogame_players.total_wrong + excluded.total_wrong,
    updated_at    = now();

  RETURN NULL;
END;
$$;

CREATE OR REPLACE TRIGGER trg_question_logs_batch_stats
    AFTER INSERT ON public.question_logs
    REFERENCING NEW TABLE AS new_rows
    FOR EACH STATEMENT
    EXECUTE FUNCTION public.process_question_stats_batch();
```

### 5. Row Level Security (RLS)

```sql
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.countries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.question_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.geogame_players ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.geogame_mode_stats ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.geogame_country_stats ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.geogame_daily_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.feedbacks ENABLE ROW LEVEL SECURITY;

-- Profiles & Leaderboard (public read)
CREATE POLICY "Anyone can view all profiles"
    ON public.profiles FOR SELECT USING (true);

CREATE POLICY "Public can read player totals"
    ON public.geogame_players FOR SELECT USING (true);

CREATE POLICY "Public can read mode stats"
    ON public.geogame_mode_stats FOR SELECT USING (true);

-- Country stats (private to each user)
CREATE POLICY "Users can view their own country stats"
    ON public.geogame_country_stats FOR SELECT
    USING (auth.uid() = user_id);

-- Question logs (authenticated users manage only their own rows)
CREATE POLICY "Users can view their own question logs"
    ON public.question_logs FOR SELECT TO authenticated
    USING ((SELECT auth.uid()) = user_id);

CREATE POLICY "Users can insert their own question logs"
    ON public.question_logs FOR INSERT TO authenticated
    WITH CHECK ((SELECT auth.uid()) = user_id);

CREATE POLICY "Users can update their own question logs"
    ON public.question_logs FOR UPDATE TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

-- Daily Challenge progress (private to each user)
REVOKE ALL ON public.geogame_daily_progress FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE ON public.geogame_daily_progress TO authenticated;

CREATE POLICY "Users can view their own daily progress"
    ON public.geogame_daily_progress FOR SELECT TO authenticated
    USING ((SELECT auth.uid()) = user_id);

CREATE POLICY "Users can insert their own daily progress"
    ON public.geogame_daily_progress FOR INSERT TO authenticated
    WITH CHECK ((SELECT auth.uid()) = user_id);

CREATE POLICY "Users can update their own daily progress"
    ON public.geogame_daily_progress FOR UPDATE TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

-- Evening streak reminder: the phone asks "is this day finished?" in the
-- background, where refreshing the user's session could sign them out.
-- The secret check_key only answers that one question.
CREATE OR REPLACE FUNCTION public.geogame_daily_finished(p_key uuid, p_day text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT COALESCE((
        SELECT length(days ->> p_day) >= 10
        FROM public.geogame_daily_progress
        WHERE check_key = p_key
    ), false);
$$;
REVOKE ALL ON FUNCTION public.geogame_daily_finished(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.geogame_daily_finished(uuid, text) TO anon, authenticated;

-- Feedback (authenticated users can submit their own feedback)
CREATE POLICY "Users can insert feedback"
    ON public.feedbacks FOR INSERT TO authenticated
    WITH CHECK (auth.uid() = user_id);
```

---

## ⚙️ Optional: Discord Webhook on New Feedback

If you want instant Discord notifications when a user submits feedback, enable the `pg_net` extension and create a trigger on `public.feedbacks` using your own webhook URL (avoid committing live webhook URLs to public repositories; consider storing secrets in Supabase Vault).
