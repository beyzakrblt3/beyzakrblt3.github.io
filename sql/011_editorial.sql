BEGIN;
CREATE TABLE public.editorial_articles (
 content_id uuid PRIMARY KEY REFERENCES public.contents(id) ON DELETE CASCADE,
 summary text NOT NULL DEFAULT '' CHECK (char_length(summary)<=1000),
 body text NOT NULL DEFAULT '' CHECK (char_length(body)<=100000),
 category text NOT NULL DEFAULT '' CHECK (char_length(category)<=120),
 tags text NOT NULL DEFAULT '' CHECK (char_length(tags)<=500),
 cover_url text CHECK (cover_url IS NULL OR (cover_url ~ '^https://' AND char_length(cover_url)<=2000)),
 sources text NOT NULL DEFAULT '' CHECK (char_length(sources)<=10000),
 published_at timestamptz,
 updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.editorial_articles ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.editorial_articles FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.editorial_articles TO anon,authenticated;
CREATE POLICY editorial_public ON public.editorial_articles FOR SELECT TO anon,authenticated USING (EXISTS (SELECT 1 FROM public.contents c WHERE c.id=content_id AND c.is_published AND c.content_type IN ('essay','business')));
CREATE POLICY editorial_admin ON public.editorial_articles FOR SELECT TO authenticated USING ((SELECT private.is_admin()));
CREATE FUNCTION public.save_editorial(p_id uuid,p_data jsonb) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v_id uuid; v_type text; v_title text; v_body text; v_publish boolean;
BEGIN
 IF NOT coalesce(private.is_admin(),false) THEN RAISE EXCEPTION 'Admin required'; END IF;
 v_type:=p_data->>'type'; v_title:=trim(p_data->>'title'); v_body:=coalesce(p_data->>'body',''); v_publish:=coalesce((p_data->>'is_published')::boolean,false);
 IF v_type IS NULL OR v_type NOT IN ('essay','business') OR v_title IS NULL OR char_length(v_title) NOT BETWEEN 1 AND 300 THEN RAISE EXCEPTION 'Geçersiz başlık veya bölüm'; END IF;
 IF v_publish AND trim(v_body)='' THEN RAISE EXCEPTION 'Yayın için yazı metni gerekli'; END IF;
 IF p_id IS NULL THEN
  v_id:=gen_random_uuid(); INSERT INTO public.contents(id,content_type,slug,title,is_published) VALUES(v_id,v_type,'article-'||v_id::text,v_title,v_publish);
 ELSE
  SELECT a.content_id INTO STRICT v_id FROM public.editorial_articles a JOIN public.contents c ON c.id=a.content_id WHERE a.content_id=p_id AND c.content_type=v_type FOR UPDATE OF a,c;
  UPDATE public.contents SET title=v_title,is_published=v_publish WHERE id=v_id;
 END IF;
 INSERT INTO public.editorial_articles(content_id,summary,body,category,tags,cover_url,sources,published_at)
 VALUES(v_id,coalesce(p_data->>'summary',''),v_body,coalesce(p_data->>'category',''),coalesce(p_data->>'tags',''),nullif(p_data->>'cover_url',''),coalesce(p_data->>'sources',''),CASE WHEN v_publish THEN now() END)
 ON CONFLICT(content_id) DO UPDATE SET summary=excluded.summary,body=excluded.body,category=excluded.category,tags=excluded.tags,cover_url=excluded.cover_url,sources=excluded.sources,published_at=coalesce(public.editorial_articles.published_at,excluded.published_at),updated_at=now();
 RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.save_editorial(uuid,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.save_editorial(uuid,jsonb) TO authenticated;
CREATE FUNCTION public.delete_editorial(p_id uuid) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF NOT coalesce(private.is_admin(),false) THEN RAISE EXCEPTION 'Admin required'; END IF;
 DELETE FROM public.contents c WHERE c.id=p_id AND c.content_type IN ('essay','business') AND EXISTS (SELECT 1 FROM public.editorial_articles a WHERE a.content_id=c.id);
END; $$;
REVOKE ALL ON FUNCTION public.delete_editorial(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.delete_editorial(uuid) TO authenticated;
INSERT INTO storage.buckets(id,name,public,file_size_limit,allowed_mime_types) VALUES ('bk-editorial-covers','bk-editorial-covers',true,5242880,ARRAY['image/jpeg','image/png','image/webp']) ON CONFLICT(id) DO NOTHING;
CREATE POLICY bk_editorial_cover_insert ON storage.objects FOR INSERT TO authenticated WITH CHECK(bucket_id='bk-editorial-covers' AND (SELECT private.is_admin()));
NOTIFY pgrst,'reload schema';
COMMIT;
