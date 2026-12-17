BEGIN;
CREATE TABLE public.travel_options (
 kind text NOT NULL CHECK(kind IN ('country','city','category')),
 parent text NOT NULL DEFAULT '' CHECK(char_length(parent)<=120),
 name text NOT NULL CHECK(char_length(trim(name)) BETWEEN 1 AND 120 AND position(',' in name)=0),
 PRIMARY KEY(kind,parent,name),
 CHECK((kind='city' AND char_length(trim(parent))>0) OR (kind<>'city' AND parent=''))
);
ALTER TABLE public.travel_options ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.travel_options FROM PUBLIC,anon,authenticated;
GRANT SELECT,INSERT ON public.travel_options TO authenticated;
CREATE POLICY travel_options_read ON public.travel_options FOR SELECT TO authenticated USING ((SELECT private.is_admin()));
CREATE POLICY travel_options_add ON public.travel_options FOR INSERT TO authenticated WITH CHECK ((SELECT private.is_admin()));
NOTIFY pgrst,'reload schema';
COMMIT;
