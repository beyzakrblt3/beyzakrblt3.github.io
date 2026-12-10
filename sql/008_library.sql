BEGIN;
CREATE TABLE public.books (
 content_id uuid PRIMARY KEY REFERENCES public.contents(id) ON DELETE CASCADE,
 author text NOT NULL CHECK (char_length(trim(author)) BETWEEN 1 AND 300),
 owned boolean, reading_status text NOT NULL DEFAULT 'unknown' CHECK (reading_status IN ('unknown','unread','reading','completed','planned','abandoned')),
 isbn text CHECK (isbn IS NULL OR isbn ~ '^([0-9]{13}|[0-9]{9}[0-9X])$'), publisher text, pages integer CHECK(pages > 0), rating integer CHECK(rating BETWEEN 1 AND 5),
 started_at date, finished_at date, category text, cover_url text, review text, analysis text, quotes text,
 review_id uuid UNIQUE REFERENCES public.contents(id) ON DELETE SET NULL,
 analysis_id uuid UNIQUE REFERENCES public.contents(id) ON DELETE SET NULL,
 CHECK(started_at IS NULL OR finished_at IS NULL OR finished_at >= started_at)
);
ALTER TABLE public.books ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.books FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.books TO anon, authenticated;
CREATE POLICY books_public ON public.books FOR SELECT TO anon, authenticated USING (EXISTS (SELECT 1 FROM public.contents c WHERE c.id=content_id AND c.is_published AND c.content_type='book'));
CREATE POLICY books_admin ON public.books FOR SELECT TO authenticated USING ((SELECT private.is_admin()));
CREATE OR REPLACE FUNCTION public.save_library_book(p_id uuid,p_data jsonb) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v_id uuid; v_review uuid; v_analysis uuid; v_title text; v_slug text; v_publish boolean; v_review_text text; v_analysis_text text;
BEGIN
 IF NOT private.is_admin() THEN RAISE EXCEPTION 'Admin required'; END IF;
 v_title := trim(p_data->>'title'); v_publish := coalesce((p_data->>'is_published')::boolean,false);
 IF v_title IS NULL OR char_length(v_title) NOT BETWEEN 1 AND 300 THEN RAISE EXCEPTION 'Invalid title'; END IF;
 v_review_text := nullif(trim(p_data->>'review'),''); v_analysis_text := nullif(trim(p_data->>'analysis'),'');
 IF p_id IS NULL THEN
  v_id := gen_random_uuid(); v_slug := 'book-'||v_id::text;
  INSERT INTO public.contents(id,content_type,slug,title,is_published) VALUES(v_id,'book',v_slug,v_title,v_publish);
 ELSE
  SELECT b.content_id,b.review_id,b.analysis_id INTO STRICT v_id,v_review,v_analysis FROM public.books b WHERE b.content_id=p_id FOR UPDATE;
  UPDATE public.contents SET title=v_title,is_published=v_publish WHERE id=v_id;
 END IF;
 IF v_review IS NULL AND v_review_text IS NOT NULL THEN
  INSERT INTO public.contents(content_type,slug,title,is_published) VALUES('book_review','review-'||v_id::text,v_title||' — İnceleme',v_publish) RETURNING id INTO v_review;
 ELSIF v_review IS NOT NULL THEN UPDATE public.contents SET title=v_title||' — İnceleme',is_published=v_publish AND v_review_text IS NOT NULL WHERE id=v_review; END IF;
 IF v_analysis IS NULL AND v_analysis_text IS NOT NULL THEN
  INSERT INTO public.contents(content_type,slug,title,is_published) VALUES('book_analysis','analysis-'||v_id::text,v_title||' — Analiz',v_publish) RETURNING id INTO v_analysis;
 ELSIF v_analysis IS NOT NULL THEN UPDATE public.contents SET title=v_title||' — Analiz',is_published=v_publish AND v_analysis_text IS NOT NULL WHERE id=v_analysis; END IF;
 INSERT INTO public.books(content_id,author,owned,reading_status,isbn,publisher,pages,rating,started_at,finished_at,category,cover_url,review,analysis,quotes,review_id,analysis_id)
 VALUES(v_id,trim(p_data->>'author'),(p_data->>'owned')::boolean,p_data->>'reading_status',nullif(p_data->>'isbn',''),nullif(p_data->>'publisher',''),(p_data->>'pages')::integer,(p_data->>'rating')::integer,(p_data->>'started_at')::date,(p_data->>'finished_at')::date,nullif(p_data->>'category',''),nullif(p_data->>'cover_url',''),v_review_text,v_analysis_text,nullif(p_data->>'quotes',''),v_review,v_analysis)
 ON CONFLICT(content_id) DO UPDATE SET author=excluded.author,owned=excluded.owned,reading_status=excluded.reading_status,isbn=excluded.isbn,publisher=excluded.publisher,pages=excluded.pages,rating=excluded.rating,started_at=excluded.started_at,finished_at=excluded.finished_at,category=excluded.category,cover_url=excluded.cover_url,review=excluded.review,analysis=excluded.analysis,quotes=excluded.quotes,review_id=excluded.review_id,analysis_id=excluded.analysis_id;
 RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.save_library_book(uuid,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.save_library_book(uuid,jsonb) TO authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;
