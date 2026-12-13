BEGIN;
CREATE TABLE public.portfolio_projects (
 content_id uuid PRIMARY KEY REFERENCES public.contents(id) ON DELETE CASCADE,
 category text NOT NULL DEFAULT '' CHECK(char_length(category)<=500),
 technologies text NOT NULL DEFAULT '' CHECK(char_length(technologies)<=1000),
 summary text NOT NULL DEFAULT '' CHECK(char_length(summary)<=1000),
 body text NOT NULL DEFAULT '' CHECK(char_length(body)<=100000),
 role text NOT NULL DEFAULT '' CHECK(char_length(role)<=2000),
 achievements text NOT NULL DEFAULT '' CHECK(char_length(achievements)<=3000),
 github_url text NOT NULL DEFAULT '' CHECK(char_length(github_url)<=2000) CHECK(github_url='' OR github_url ~ '^https://'),
 demo_url text NOT NULL DEFAULT '' CHECK(char_length(demo_url)<=2000) CHECK(demo_url='' OR demo_url ~ '^https://'),
 website_url text NOT NULL DEFAULT '' CHECK(char_length(website_url)<=2000) CHECK(website_url='' OR website_url ~ '^https://'),
 status text NOT NULL CHECK(status IN ('completed','ongoing','planned')),
 team_type text NOT NULL CHECK(team_type IN ('individual','team')),
 start_date date, end_date date, featured boolean NOT NULL DEFAULT false,
 photos jsonb NOT NULL DEFAULT '[]' CHECK(jsonb_typeof(photos)='array' AND jsonb_array_length(photos)<=20),
 cover_index integer NOT NULL DEFAULT 0 CHECK(cover_index>=0 AND cover_index<greatest(1,jsonb_array_length(photos))),
 updated_at timestamptz NOT NULL DEFAULT now(),
 CHECK(end_date IS NULL OR (start_date IS NOT NULL AND end_date>=start_date))
);
ALTER TABLE public.portfolio_projects ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.portfolio_projects FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.portfolio_projects TO anon,authenticated;
CREATE POLICY project_public ON public.portfolio_projects FOR SELECT TO anon,authenticated USING (EXISTS(SELECT 1 FROM public.contents c WHERE c.id=content_id AND c.content_type='project' AND c.is_published));
CREATE POLICY project_admin ON public.portfolio_projects FOR SELECT TO authenticated USING ((SELECT private.is_admin()));
CREATE FUNCTION public.save_project(p_id uuid,p_data jsonb) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v_id uuid; v_title text; v_pub boolean; v_photos jsonb; v_item jsonb;
BEGIN
 IF NOT coalesce(private.is_admin(),false) THEN RAISE EXCEPTION 'Admin required'; END IF;
 v_title:=trim(p_data->>'title'); v_pub:=coalesce((p_data->>'is_published')::boolean,false); v_photos:=coalesce(p_data->'photos','[]'::jsonb);
 IF v_title IS NULL OR char_length(v_title) NOT BETWEEN 1 AND 300 THEN RAISE EXCEPTION 'Başlık gerekli'; END IF;
 IF jsonb_typeof(v_photos)<>'array' OR jsonb_array_length(v_photos)>20 THEN RAISE EXCEPTION 'Fotoğraf listesi geçersiz'; END IF;
 FOR v_item IN SELECT value FROM jsonb_array_elements(v_photos) LOOP
 IF jsonb_typeof(v_item)<>'object' OR coalesce(v_item->>'url','') !~ '^https://[^/]+/storage/v1/object/public/bk-project-photos/[a-f0-9-]+[.]jpg$' OR char_length(coalesce(v_item->>'title',''))>200 OR char_length(coalesce(v_item->>'caption',''))>1000 THEN RAISE EXCEPTION 'Fotoğraf bilgisi geçersiz'; END IF;
 END LOOP;
 IF p_id IS NULL THEN
 v_id:=gen_random_uuid(); INSERT INTO public.contents(id,content_type,slug,title,is_published) VALUES(v_id,'project','project-'||v_id::text,v_title,v_pub);
 ELSE
 SELECT a.content_id INTO STRICT v_id FROM public.portfolio_projects a JOIN public.contents c ON c.id=a.content_id WHERE a.content_id=p_id AND c.content_type='project' FOR UPDATE OF a,c;
 UPDATE public.contents SET title=v_title,is_published=v_pub WHERE id=v_id;
 END IF;
 INSERT INTO public.portfolio_projects(content_id,category,technologies,summary,body,role,achievements,github_url,demo_url,website_url,status,team_type,start_date,end_date,featured,photos,cover_index) VALUES(v_id,coalesce(p_data->>'category',''),coalesce(p_data->>'technologies',''),coalesce(p_data->>'summary',''),coalesce(p_data->>'body',''),coalesce(p_data->>'role',''),coalesce(p_data->>'achievements',''),coalesce(p_data->>'github_url',''),coalesce(p_data->>'demo_url',''),coalesce(p_data->>'website_url',''),p_data->>'status',p_data->>'team_type',nullif(p_data->>'start_date','')::date,nullif(p_data->>'end_date','')::date,coalesce((p_data->>'featured')::boolean,false),v_photos,coalesce((p_data->>'cover_index')::integer,0))
 ON CONFLICT(content_id) DO UPDATE SET category=excluded.category,technologies=excluded.technologies,summary=excluded.summary,body=excluded.body,role=excluded.role,achievements=excluded.achievements,github_url=excluded.github_url,demo_url=excluded.demo_url,website_url=excluded.website_url,status=excluded.status,team_type=excluded.team_type,start_date=excluded.start_date,end_date=excluded.end_date,featured=excluded.featured,photos=excluded.photos,cover_index=excluded.cover_index,updated_at=now();
 RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.save_project(uuid,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.save_project(uuid,jsonb) TO authenticated;
CREATE FUNCTION public.delete_project(p_id uuid) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF NOT coalesce(private.is_admin(),false) THEN RAISE EXCEPTION 'Admin required'; END IF;
 DELETE FROM public.contents c WHERE c.id=p_id AND c.content_type='project' AND EXISTS(SELECT 1 FROM public.portfolio_projects a WHERE a.content_id=c.id);
END; $$;
REVOKE ALL ON FUNCTION public.delete_project(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.delete_project(uuid) TO authenticated;
INSERT INTO storage.buckets(id,name,public,file_size_limit,allowed_mime_types) VALUES('bk-project-photos','bk-project-photos',true,5242880,ARRAY['image/jpeg']) ON CONFLICT(id) DO NOTHING;
CREATE POLICY project_photo_insert ON storage.objects FOR INSERT TO authenticated WITH CHECK(bucket_id='bk-project-photos' AND (SELECT private.is_admin()));
NOTIFY pgrst,'reload schema';
COMMIT;
