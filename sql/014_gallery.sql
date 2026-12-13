BEGIN;
CREATE TABLE public.gallery_albums (
 content_id uuid PRIMARY KEY REFERENCES public.contents(id) ON DELETE CASCADE,
 country text NOT NULL DEFAULT '' CHECK(char_length(country)<=120), city text NOT NULL DEFAULT '' CHECK(char_length(city)<=120),
 category text NOT NULL DEFAULT '' CHECK(char_length(category)<=120), tags text NOT NULL DEFAULT '' CHECK(char_length(tags)<=500),
 description text NOT NULL DEFAULT '' CHECK(char_length(description)<=2000), taken_on date,
 photos jsonb NOT NULL DEFAULT '[]' CHECK(jsonb_typeof(photos)='array' AND jsonb_array_length(photos)<=30),
 cover_index integer NOT NULL DEFAULT 0 CHECK(cover_index>=0), updated_at timestamptz NOT NULL DEFAULT now(),
 CHECK(cover_index < greatest(1,jsonb_array_length(photos)))
);
ALTER TABLE public.gallery_albums ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.gallery_albums FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.gallery_albums TO anon,authenticated;
CREATE POLICY gallery_public ON public.gallery_albums FOR SELECT TO anon,authenticated USING (EXISTS(SELECT 1 FROM public.contents c WHERE c.id=content_id AND c.content_type='photo' AND c.is_published));
CREATE POLICY gallery_admin ON public.gallery_albums FOR SELECT TO authenticated USING ((SELECT private.is_admin()));
CREATE FUNCTION public.save_gallery(p_id uuid,p_data jsonb) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v_id uuid; v_title text; v_pub boolean; v_photos jsonb; v_item jsonb;
BEGIN
 IF NOT coalesce(private.is_admin(),false) THEN RAISE EXCEPTION 'Admin required'; END IF;
 v_title:=trim(p_data->>'title'); v_pub:=coalesce((p_data->>'is_published')::boolean,false); v_photos:=coalesce(p_data->'photos','[]'::jsonb);
 IF v_title IS NULL OR char_length(v_title) NOT BETWEEN 1 AND 300 THEN RAISE EXCEPTION 'Başlık gerekli'; END IF;
 IF jsonb_typeof(v_photos)<>'array' OR jsonb_array_length(v_photos)>30 THEN RAISE EXCEPTION 'Fotoğraf listesi geçersiz'; END IF;
 IF v_pub AND jsonb_array_length(v_photos)=0 THEN RAISE EXCEPTION 'Yayın için fotoğraf gerekli'; END IF;
 FOR v_item IN SELECT value FROM jsonb_array_elements(v_photos) LOOP
 IF jsonb_typeof(v_item)<>'object' OR coalesce(v_item->>'url','') !~ '^https://[^/]+/storage/v1/object/public/bk-gallery-photos/[a-f0-9-]+[.]jpg$' OR char_length(v_item->>'url')>2000 OR char_length(coalesce(v_item->>'title',''))>200 OR char_length(coalesce(v_item->>'caption',''))>1000 OR char_length(coalesce(v_item->>'date',''))>10 THEN RAISE EXCEPTION 'Fotoğraf bilgisi geçersiz'; END IF;
 END LOOP;
 IF p_id IS NULL THEN
 v_id:=gen_random_uuid(); INSERT INTO public.contents(id,content_type,slug,title,is_published) VALUES(v_id,'photo','album-'||v_id::text,v_title,v_pub);
 ELSE
 SELECT a.content_id INTO STRICT v_id FROM public.gallery_albums a JOIN public.contents c ON c.id=a.content_id WHERE a.content_id=p_id AND c.content_type='photo' FOR UPDATE OF a,c;
 UPDATE public.contents SET title=v_title,is_published=v_pub WHERE id=v_id;
 END IF;
 INSERT INTO public.gallery_albums(content_id,country,city,category,tags,description,taken_on,photos,cover_index) VALUES(v_id,coalesce(p_data->>'country',''),coalesce(p_data->>'city',''),coalesce(p_data->>'category',''),coalesce(p_data->>'tags',''),coalesce(p_data->>'description',''),nullif(p_data->>'taken_on','')::date,v_photos,coalesce((p_data->>'cover_index')::integer,0))
 ON CONFLICT(content_id) DO UPDATE SET country=excluded.country,city=excluded.city,category=excluded.category,tags=excluded.tags,description=excluded.description,taken_on=excluded.taken_on,photos=excluded.photos,cover_index=excluded.cover_index,updated_at=now();
 RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.save_gallery(uuid,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.save_gallery(uuid,jsonb) TO authenticated;
CREATE FUNCTION public.delete_gallery(p_id uuid) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF NOT coalesce(private.is_admin(),false) THEN RAISE EXCEPTION 'Admin required'; END IF;
 DELETE FROM public.contents c WHERE c.id=p_id AND c.content_type='photo' AND EXISTS(SELECT 1 FROM public.gallery_albums a WHERE a.content_id=c.id);
END; $$;
REVOKE ALL ON FUNCTION public.delete_gallery(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.delete_gallery(uuid) TO authenticated;
INSERT INTO storage.buckets(id,name,public,file_size_limit,allowed_mime_types) VALUES('bk-gallery-photos','bk-gallery-photos',true,5242880,ARRAY['image/jpeg']) ON CONFLICT(id) DO NOTHING;
CREATE POLICY gallery_photo_insert ON storage.objects FOR INSERT TO authenticated WITH CHECK(bucket_id='bk-gallery-photos' AND (SELECT private.is_admin()));
NOTIFY pgrst,'reload schema';
COMMIT;
