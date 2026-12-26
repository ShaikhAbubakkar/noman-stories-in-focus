CREATE TYPE public.app_role AS ENUM ('admin', 'moderator', 'user');
CREATE TYPE public.post_kind AS ENUM ('blog', 'data', 'photo');

CREATE TABLE public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email text NOT NULL,
  display_name text NOT NULL DEFAULT 'Noman Shaikh',
  email_verified boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT (id, display_name, created_at, updated_at) ON public.profiles TO authenticated;
GRANT UPDATE (display_name, updated_at) ON public.profiles TO authenticated;
GRANT ALL ON public.profiles TO service_role;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.user_roles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  role public.app_role NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, role)
);
CREATE INDEX user_roles_user_id_idx ON public.user_roles (user_id);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.user_roles TO authenticated;
GRANT ALL ON public.user_roles TO service_role;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
CREATE OR REPLACE FUNCTION public.has_role(_user_id uuid, _role public.app_role)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = _user_id AND role = _role) $$;
REVOKE EXECUTE ON FUNCTION public.has_role(uuid, public.app_role) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.has_role(uuid, public.app_role) TO authenticated, service_role;
CREATE POLICY "Users and admins can read profiles" ON public.profiles FOR SELECT TO authenticated
  USING (id = (SELECT auth.uid()) OR (SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));
CREATE POLICY "Users can update their display name" ON public.profiles FOR UPDATE TO authenticated
  USING (id = (SELECT auth.uid())) WITH CHECK (id = (SELECT auth.uid()));
CREATE POLICY "Users and admins can view roles" ON public.user_roles FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()) OR (SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));
CREATE POLICY "Admins can add roles" ON public.user_roles FOR INSERT TO authenticated
  WITH CHECK ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));
CREATE POLICY "Admins can update roles" ON public.user_roles FOR UPDATE TO authenticated
  USING ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)))
  WITH CHECK ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));
CREATE POLICY "Admins can remove roles" ON public.user_roles FOR DELETE TO authenticated
  USING ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));

CREATE TABLE public.newsletter_subscribers (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  email text NOT NULL,
  subscribed boolean NOT NULL DEFAULT true,
  subscribed_at timestamptz NOT NULL DEFAULT now(),
  unsubscribed_at timestamptz,
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX newsletter_subscribers_subscribed_at_idx ON public.newsletter_subscribers (subscribed, subscribed_at DESC);
GRANT SELECT ON public.newsletter_subscribers TO authenticated;
GRANT UPDATE (subscribed, unsubscribed_at, updated_at) ON public.newsletter_subscribers TO authenticated;
GRANT ALL ON public.newsletter_subscribers TO service_role;
ALTER TABLE public.newsletter_subscribers ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Subscribers and admins can view subscriptions" ON public.newsletter_subscribers FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()) OR (SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));
CREATE POLICY "Subscribers and admins can change subscription status" ON public.newsletter_subscribers FOR UPDATE TO authenticated
  USING (user_id = (SELECT auth.uid()) OR (SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)))
  WITH CHECK (user_id = (SELECT auth.uid()) OR (SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));

CREATE TABLE public.posts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  slug text NOT NULL UNIQUE,
  title text NOT NULL,
  excerpt text NOT NULL DEFAULT '',
  body text NOT NULL DEFAULT '',
  category text NOT NULL DEFAULT 'Notes',
  post_type public.post_kind NOT NULL DEFAULT 'blog',
  status text NOT NULL DEFAULT 'draft',
  author_name text NOT NULL DEFAULT 'Noman Shaikh',
  cover_image_url text,
  chart_data jsonb NOT NULL DEFAULT '[]'::jsonb,
  gallery jsonb NOT NULL DEFAULT '[]'::jsonb,
  featured boolean NOT NULL DEFAULT false,
  created_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  published_at timestamptz
);
CREATE INDEX posts_public_feed_idx ON public.posts (status, post_type, published_at DESC, id);
CREATE INDEX posts_created_by_idx ON public.posts (created_by);
GRANT SELECT ON public.posts TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.posts TO authenticated;
GRANT ALL ON public.posts TO service_role;
ALTER TABLE public.posts ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Anyone can read published posts" ON public.posts FOR SELECT TO anon
  USING (status = 'published');
CREATE POLICY "Visitors and admins can read posts" ON public.posts FOR SELECT TO authenticated
  USING (status = 'published' OR (SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));
CREATE POLICY "Admins can create posts" ON public.posts FOR INSERT TO authenticated
  WITH CHECK ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));
CREATE POLICY "Admins can edit posts" ON public.posts FOR UPDATE TO authenticated
  USING ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)))
  WITH CHECK ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));
CREATE POLICY "Admins can remove posts" ON public.posts FOR DELETE TO authenticated
  USING ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));

CREATE TABLE public.comments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id uuid NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  body text NOT NULL,
  status text NOT NULL DEFAULT 'pending',
  created_at timestamptz NOT NULL DEFAULT now(),
  moderated_at timestamptz
);
CREATE INDEX comments_post_created_idx ON public.comments (post_id, created_at DESC, id);
CREATE INDEX comments_user_created_idx ON public.comments (user_id, created_at DESC);
GRANT SELECT ON public.comments TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.comments TO authenticated;
GRANT ALL ON public.comments TO service_role;
ALTER TABLE public.comments ENABLE ROW LEVEL SECURITY;
CREATE OR REPLACE FUNCTION public.can_current_user_comment()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles p
    JOIN public.newsletter_subscribers s ON s.user_id = p.id
    WHERE p.id = (SELECT auth.uid()) AND p.email_verified = true AND s.subscribed = true
  )
$$;
REVOKE EXECUTE ON FUNCTION public.can_current_user_comment() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_current_user_comment() TO authenticated, service_role;
CREATE POLICY "Anyone can read approved comments on published posts" ON public.comments FOR SELECT TO anon
  USING (status = 'approved' AND EXISTS (SELECT 1 FROM public.posts p WHERE p.id = post_id AND p.status = 'published'));
CREATE POLICY "Readers can view approved and own comments" ON public.comments FOR SELECT TO authenticated
  USING (
    (status = 'approved' AND EXISTS (SELECT 1 FROM public.posts p WHERE p.id = post_id AND p.status = 'published'))
    OR user_id = (SELECT auth.uid())
    OR (SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role))
  );
CREATE POLICY "Verified subscribers can comment on published posts" ON public.comments FOR INSERT TO authenticated
  WITH CHECK (
    user_id = (SELECT auth.uid()) AND (SELECT public.can_current_user_comment())
    AND EXISTS (SELECT 1 FROM public.posts p WHERE p.id = post_id AND p.status = 'published')
  );
CREATE POLICY "Admins can moderate comments" ON public.comments FOR UPDATE TO authenticated
  USING ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)))
  WITH CHECK ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));
CREATE POLICY "Admins can remove comments" ON public.comments FOR DELETE TO authenticated
  USING ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));

CREATE TABLE public.contact_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  email text NOT NULL,
  subject text NOT NULL,
  message text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX contact_messages_created_idx ON public.contact_messages (created_at DESC, id);
GRANT INSERT ON public.contact_messages TO anon, authenticated;
GRANT SELECT, UPDATE, DELETE ON public.contact_messages TO authenticated;
GRANT ALL ON public.contact_messages TO service_role;
ALTER TABLE public.contact_messages ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Visitors can send contact messages" ON public.contact_messages FOR INSERT TO anon, authenticated WITH CHECK (true);
CREATE POLICY "Only admins can read contact messages" ON public.contact_messages FOR SELECT TO authenticated
  USING ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));
CREATE POLICY "Only admins can update contact messages" ON public.contact_messages FOR UPDATE TO authenticated
  USING ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)))
  WITH CHECK ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));
CREATE POLICY "Only admins can remove contact messages" ON public.contact_messages FOR DELETE TO authenticated
  USING ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));

CREATE OR REPLACE FUNCTION public.sync_auth_user()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO public.profiles (id, email, display_name, email_verified)
      VALUES (NEW.id, NEW.email, COALESCE(NULLIF(NEW.raw_user_meta_data->>'display_name', ''), 'Noman Shaikh'), NEW.email_confirmed_at IS NOT NULL)
      ON CONFLICT (id) DO NOTHING;
    INSERT INTO public.newsletter_subscribers (user_id, email, subscribed)
      VALUES (NEW.id, NEW.email, true)
      ON CONFLICT (user_id) DO NOTHING;
  ELSE
    UPDATE public.profiles SET email = NEW.email, email_verified = NEW.email_confirmed_at IS NOT NULL, updated_at = now() WHERE id = NEW.id;
    UPDATE public.newsletter_subscribers SET email = NEW.email, updated_at = now() WHERE user_id = NEW.id;
  END IF;
  IF NEW.email_confirmed_at IS NOT NULL AND lower(NEW.email) = 'abubakkarss0101@gmail.com' THEN
    INSERT INTO public.user_roles (user_id, role) VALUES (NEW.id, 'admin') ON CONFLICT (user_id, role) DO NOTHING;
  END IF;
  RETURN NEW;
END;
$$;
CREATE TRIGGER portal_auth_user_created AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.sync_auth_user();
CREATE TRIGGER portal_auth_user_updated AFTER UPDATE OF email, email_confirmed_at ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.sync_auth_user();
INSERT INTO public.profiles (id, email, display_name, email_verified)
SELECT id, email, 'Noman Shaikh', true FROM auth.users
WHERE lower(email) = 'abubakkarss0101@gmail.com' AND email_confirmed_at IS NOT NULL
ON CONFLICT (id) DO NOTHING;
INSERT INTO public.user_roles (user_id, role)
SELECT id, 'admin' FROM auth.users WHERE lower(email) = 'abubakkarss0101@gmail.com' AND email_confirmed_at IS NOT NULL
ON CONFLICT (user_id, role) DO NOTHING;

CREATE POLICY "Admins can read uploaded portal photos" ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'portal-photos' AND (SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));
CREATE POLICY "Admins can upload portal photos" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'portal-photos' AND (SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));
CREATE POLICY "Admins can update uploaded portal photos" ON storage.objects FOR UPDATE TO authenticated
  USING (bucket_id = 'portal-photos' AND (SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)))
  WITH CHECK (bucket_id = 'portal-photos' AND (SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));
CREATE POLICY "Admins can remove uploaded portal photos" ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'portal-photos' AND (SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));

INSERT INTO public.posts (slug, title, excerpt, body, category, post_type, status, author_name, chart_data, gallery, featured, published_at) VALUES
('the-city-wakes-before-the-sun', 'The city wakes before the sun', 'A quiet walk through the little routines that happen before the day gets loud.', 'The first hour belongs to the people who make a place feel like itself. Shutters rise, the kettle clicks on, and a familiar corner slowly turns into a meeting place.\n\nNone of it makes the headlines. Together, these ordinary gestures are a kind of local infrastructure: a reason to pause, to notice, and to return tomorrow.', 'City notes', 'blog', 'published', 'Noman Shaikh', '[]'::jsonb, '[]'::jsonb, true, now() - interval '2 hours'),
('a-small-map-of-good-neighbours', 'A small map of good neighbours', 'The best neighbourhood guide is often the person who remembers your usual order.', 'A neighbourhood is easier to understand at walking speed. Its map is made of doorways, benches and the shopkeeper who asks whether the week is going all right.\n\nThis is not nostalgia for a perfect past. It is an invitation to make more room for the small courtesies that are still possible now.', 'Everyday life', 'blog', 'published', 'Noman Shaikh', '[]'::jsonb, '[]'::jsonb, true, now() - interval '1 day'),
('a-city-after-the-rain', 'A city after the rain', 'After the clouds pass, the streets offer a new way to look at familiar routes.', 'Rain changes the pace of a street. People wait beneath awnings, water gathers along the curb, and a long route becomes a series of smaller sheltered steps.\n\nThese are placeholders for a future photo essay.', 'Photo essay', 'photo', 'published', 'Noman Shaikh', '[]'::jsonb, '[{"caption":"A crossing just after the rain","tone":"blue"},{"caption":"Lights begin to come on at dusk","tone":"cream"}]'::jsonb, false, now() - interval '2 days'),
('four-ways-to-find-a-little-more-shade', 'Four ways to find a little more shade', 'A sample neighbourhood count, shown as a small interactive chart.', 'This sample chart records a fictional count of shaded resting places along four neighbourhood walking routes. It demonstrates the data-page format; the figures are illustrative, not survey findings.\n\nA future edition can replace these entries with a real, documented count.', 'Data desk', 'data', 'published', 'Noman Shaikh', '[{"route":"Market Road","seats":12,"trees":8},{"route":"Station Lane","seats":7,"trees":5},{"route":"Canal Walk","seats":16,"trees":13},{"route":"Old Town","seats":10,"trees":7}]'::jsonb, '[]'::jsonb, true, now() - interval '3 days'),
('windows-at-blue-hour', 'Windows at blue hour', 'A few quiet frames from the moment the lights come on.', 'A short photo note on the gentle shift from afternoon to evening. Image areas are placeholders until real photos are added.', 'Photo essay', 'photo', 'published', 'Noman Shaikh', '[]'::jsonb, '[{"caption":"Evening settles over the block","tone":"blue"},{"caption":"The same street before sunrise","tone":"cream"}]'::jsonb, false, now() - interval '4 days');