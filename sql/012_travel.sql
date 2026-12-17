BEGIN;
CREATE TABLE public.travel_routes (
 content_id uuid PRIMARY KEY REFERENCES public.contents(id) ON DELETE CASCADE,
 country text NOT NULL CHECK(char_length(trim(country)) BETWEEN 1 AND 120),
 city text NOT NULL CHECK(char_length(trim(city)) BETWEEN 1 AND 120),
 place text NOT NULL DEFAULT '' CHECK(char_length(place)<=200),
 latitude double precision CHECK(latitude BETWEEN -85.0511 AND 85.0511), longitude double precision CHECK(longitude BETWEEN -180 AND 180),
 visit_status text NOT NULL CHECK(visit_status IN ('visited','planned')),
 start_date date, end_date date,
 category text NOT NULL DEFAULT '' CHECK(char_length(category)<=120), tags text NOT NULL DEFAULT '' CHECK(char_length(tags)<=500),
 summary text NOT NULL DEFAULT '' CHECK(char_length(summary)<=1000), body text NOT NULL DEFAULT '' CHECK(char_length(body)<=100000),
 transport text NOT NULL DEFAULT '' CHECK(char_length(transport)<=1000), accommodation text NOT NULL DEFAULT '' CHECK(char_length(accommodation)<=1000), cost_note text NOT NULL DEFAULT '' CHECK(char_length(cost_note)<=1000),
 cover_url text CHECK(cover_url IS NULL OR (cover_url ~ '^https://' AND char_length(cover_url)<=2000)),
 photos text[] NOT NULL DEFAULT '{}' CHECK(cardinality(photos)<=20), updated_at timestamptz NOT NULL DEFAULT now(),
 CHECK((latitude IS NULL)=(longitude IS NULL)), CHECK(end_date IS NULL OR (start_date IS NOT NULL AND end_date>=start_date))
);
ALTER TABLE public.travel_routes ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.travel_routes FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.travel_routes TO anon,authenticated;
CREATE POLICY travel_public ON public.travel_routes FOR SELECT TO anon,authenticated USING (EXISTS(SELECT 1 FROM public.contents c WHERE c.id=content_id AND c.content_type='travel' AND c.is_published));
CREATE POLICY travel_admin ON public.travel_routes FOR SELECT TO authenticated USING ((SELECT private.is_admin()));
CREATE FUNCTION public.save_travel(p_id uuid,p_data jsonb) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v_id uuid; v_title text; v_pub boolean; v_photos text[];
BEGIN
 IF NOT coalesce(private.is_admin(),false) THEN RAISE EXCEPTION 'Admin required'; END IF;
 v_title:=trim(p_data->>'title'); v_pub:=coalesce((p_data->>'is_published')::boolean,false);
 IF v_title IS NULL OR char_length(v_title) NOT BETWEEN 1 AND 300 THEN RAISE EXCEPTION 'Başlık gerekli'; END IF;
 SELECT coalesce(array_agg(x),ARRAY[]::text[]) INTO v_photos FROM jsonb_array_elements_text(coalesce(p_data->'photos','[]'::jsonb)) AS t(x);
 IF EXISTS(SELECT 1 FROM unnest(v_photos) AS t(x) WHERE x IS NULL OR x !~ '^https://' OR char_length(x)>2000) THEN RAISE EXCEPTION 'Görsel bağlantısı geçersiz'; END IF;
 IF p_id IS NULL THEN
  v_id:=gen_random_uuid(); INSERT INTO public.contents(id,content_type,slug,title,is_published) VALUES(v_id,'travel','route-'||v_id::text,v_title,v_pub);
 ELSE
  SELECT r.content_id INTO STRICT v_id FROM public.travel_routes r JOIN public.contents c ON c.id=r.content_id WHERE r.content_id=p_id AND c.content_type='travel' FOR UPDATE OF r,c;
  UPDATE public.contents SET title=v_title,is_published=v_pub WHERE id=v_id;
 END IF;
 INSERT INTO public.travel_routes(content_id,country,city,place,latitude,longitude,visit_status,start_date,end_date,category,tags,summary,body,transport,accommodation,cost_note,cover_url,photos)
 VALUES(v_id,trim(p_data->>'country'),trim(p_data->>'city'),coalesce(p_data->>'place',''),nullif(p_data->>'latitude','')::double precision,nullif(p_data->>'longitude','')::double precision,p_data->>'visit_status',nullif(p_data->>'start_date','')::date,nullif(p_data->>'end_date','')::date,coalesce(p_data->>'category',''),coalesce(p_data->>'tags',''),coalesce(p_data->>'summary',''),coalesce(p_data->>'body',''),coalesce(p_data->>'transport',''),coalesce(p_data->>'accommodation',''),coalesce(p_data->>'cost_note',''),nullif(p_data->>'cover_url',''),v_photos)
 ON CONFLICT(content_id) DO UPDATE SET country=excluded.country,city=excluded.city,place=excluded.place,latitude=excluded.latitude,longitude=excluded.longitude,visit_status=excluded.visit_status,start_date=excluded.start_date,end_date=excluded.end_date,category=excluded.category,tags=excluded.tags,summary=excluded.summary,body=excluded.body,transport=excluded.transport,accommodation=excluded.accommodation,cost_note=excluded.cost_note,cover_url=excluded.cover_url,photos=excluded.photos,updated_at=now();
 RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.save_travel(uuid,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.save_travel(uuid,jsonb) TO authenticated;
CREATE FUNCTION public.delete_travel(p_id uuid) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF NOT coalesce(private.is_admin(),false) THEN RAISE EXCEPTION 'Admin required'; END IF;
 DELETE FROM public.contents c WHERE c.id=p_id AND c.content_type='travel' AND EXISTS(SELECT 1 FROM public.travel_routes r WHERE r.content_id=c.id);
END; $$;
REVOKE ALL ON FUNCTION public.delete_travel(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.delete_travel(uuid) TO authenticated;
INSERT INTO storage.buckets(id,name,public,file_size_limit,allowed_mime_types) VALUES('bk-travel-photos','bk-travel-photos',true,5242880,ARRAY['image/jpeg','image/png','image/webp']) ON CONFLICT(id) DO NOTHING;
CREATE POLICY travel_photo_insert ON storage.objects FOR INSERT TO authenticated WITH CHECK(bucket_id='bk-travel-photos' AND (SELECT private.is_admin()));
NOTIFY pgrst,'reload schema';
COMMIT;
