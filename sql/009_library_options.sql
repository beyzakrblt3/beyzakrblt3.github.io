BEGIN;
CREATE TABLE IF NOT EXISTS public.library_options (
 kind text NOT NULL CHECK (kind IN ('category','publisher')),
 name text NOT NULL CHECK (char_length(trim(name)) BETWEEN 1 AND 300 AND name=trim(name) AND (kind <> 'category' OR position(',' in name)=0)),
 PRIMARY KEY(kind,name)
);
CREATE UNIQUE INDEX IF NOT EXISTS library_options_normalized ON public.library_options(kind,lower(name));
ALTER TABLE public.library_options ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.library_options FROM PUBLIC,anon,authenticated;
GRANT SELECT,INSERT ON public.library_options TO authenticated;
DROP POLICY IF EXISTS library_options_read ON public.library_options;
CREATE POLICY library_options_read ON public.library_options FOR SELECT TO authenticated USING ((SELECT private.is_admin()));
DROP POLICY IF EXISTS library_options_add ON public.library_options;
CREATE POLICY library_options_add ON public.library_options FOR INSERT TO authenticated WITH CHECK ((SELECT private.is_admin()));
INSERT INTO public.library_options(kind,name) VALUES
('category','Roman'),
('category','Öykü'),
('category','Şiir'),
('category','Deneme'),
('category','Felsefe'),
('category','Psikoloji'),
('category','Sosyoloji'),
('category','Tarih'),
('category','Polisiye'),
('category','Bilim Kurgu'),
('category','Fantastik'),
('category','Klasikler'),
('category','Biyografi'),
('category','Otobiyografi'),
('category','Anı'),
('category','Bilim'),
('category','Teknoloji'),
('category','Yapay Zekâ'),
('category','Ekonomi'),
('category','Finans'),
('category','İş Dünyası'),
('category','Yönetim ve Liderlik'),
('category','Girişimcilik'),
('category','Siyaset'),
('category','Kişisel Gelişim'),
('category','Araştırma ve İnceleme'),
('category','Sanat'),
('category','Mitoloji'),
('category','Din ve İnanç'),
('category','Edebiyat'),
('publisher','Türkiye İş Bankası Kültür Yayınları'),
('publisher','Yapı Kredi Yayınları'),
('publisher','Can Yayınları'),
('publisher','İletişim Yayınları'),
('publisher','İthaki Yayınları'),
('publisher','Metis Yayınları'),
('publisher','Everest Yayınları'),
('publisher','Doğan Kitap'),
('publisher','Alfa Yayınları'),
('publisher','Remzi Kitabevi'),
('publisher','Sel Yayıncılık'),
('publisher','Ayrıntı Yayınları'),
('publisher','İnkılâp Kitabevi'),
('publisher','Timaş Yayınları'),
('publisher','Pegasus Yayınları'),
('publisher','Ketebe Yayınları'),
('publisher','Ötüken Neşriyat'),
('publisher','Dergâh Yayınları'),
('publisher','Kırmızı Kedi Yayınevi'),
('publisher','Kafka Kitap'),
('publisher','Say Yayınları'),
('publisher','Destek Yayınları'),
('publisher','Nobel Akademik Yayıncılık'),
('publisher','Kronik Kitap'),
('publisher','Fihrist Kitap'),
('publisher','Kapra Yayıncılık'),
('publisher','İndigo Kitap'),
('publisher','Koridor Yayıncılık'),
('publisher','Karbon Kitaplar'),
('publisher','İlgi Kültür Sanat Yayınları')
ON CONFLICT DO NOTHING;
INSERT INTO public.library_options(kind,name)
SELECT 'publisher',trim(publisher) FROM public.books WHERE char_length(trim(publisher)) BETWEEN 1 AND 300
ON CONFLICT DO NOTHING;
INSERT INTO public.library_options(kind,name)
SELECT 'category',trim(x) FROM public.books CROSS JOIN LATERAL unnest(string_to_array(category,',')) AS t(x) WHERE char_length(trim(x)) BETWEEN 1 AND 300
ON CONFLICT DO NOTHING;
ALTER TABLE public.books ADD COLUMN IF NOT EXISTS translator text, ADD COLUMN IF NOT EXISTS original_language text, ADD COLUMN IF NOT EXISTS edition_year integer CHECK (edition_year BETWEEN 1 AND 2100);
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
 INSERT INTO public.books(content_id,author,owned,reading_status,isbn,publisher,pages,rating,started_at,finished_at,category,cover_url,review,analysis,quotes,review_id,analysis_id,translator,original_language,edition_year)
 VALUES(v_id,trim(p_data->>'author'),(p_data->>'owned')::boolean,p_data->>'reading_status',nullif(p_data->>'isbn',''),nullif(p_data->>'publisher',''),(p_data->>'pages')::integer,(p_data->>'rating')::integer,(p_data->>'started_at')::date,(p_data->>'finished_at')::date,nullif(p_data->>'category',''),nullif(p_data->>'cover_url',''),v_review_text,v_analysis_text,nullif(p_data->>'quotes',''),v_review,v_analysis,nullif(trim(p_data->>'translator'),''),nullif(trim(p_data->>'original_language'),''),(p_data->>'edition_year')::integer)
 ON CONFLICT(content_id) DO UPDATE SET author=excluded.author,owned=excluded.owned,reading_status=excluded.reading_status,isbn=excluded.isbn,publisher=excluded.publisher,pages=excluded.pages,rating=excluded.rating,started_at=excluded.started_at,finished_at=excluded.finished_at,category=excluded.category,cover_url=excluded.cover_url,review=excluded.review,analysis=excluded.analysis,quotes=excluded.quotes,review_id=excluded.review_id,analysis_id=excluded.analysis_id,translator=excluded.translator,original_language=excluded.original_language,edition_year=excluded.edition_year;
 RETURN v_id;
END; $$;
REVOKE ALL ON FUNCTION public.save_library_book(uuid,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.save_library_book(uuid,jsonb) TO authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;
