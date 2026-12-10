BEGIN;
-- Public cover images only; no private documents or draft-sensitive pictures.
INSERT INTO storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
VALUES ('bk-book-covers','bk-book-covers',true,5242880,ARRAY['image/jpeg','image/png','image/webp'])
ON CONFLICT (id) DO NOTHING;
DROP POLICY IF EXISTS bk_book_cover_insert ON storage.objects;
CREATE POLICY bk_book_cover_insert ON storage.objects FOR INSERT TO authenticated
WITH CHECK (bucket_id='bk-book-covers' AND (SELECT private.is_admin()));
-- Narrow server-side bulk actions; all changes transactional.
CREATE OR REPLACE FUNCTION public.manage_library_books(p_ids uuid[],p_action text,p_value text DEFAULT NULL)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE b public.books%ROWTYPE; n integer:=0; v boolean;
BEGIN
 IF NOT private.is_admin() THEN RAISE EXCEPTION 'Admin required'; END IF;
 IF p_ids IS NULL OR cardinality(p_ids) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION '1–200 kitap seç'; END IF;
 IF p_action IS NULL OR p_action NOT IN ('publish','unpublish','delete','owned','reading','category') THEN RAISE EXCEPTION 'Invalid action'; END IF;
 IF p_action='owned' AND (p_value IS NULL OR p_value NOT IN ('true','false','unknown')) THEN RAISE EXCEPTION 'Invalid ownership'; END IF;
 IF p_action='reading' AND (p_value IS NULL OR p_value NOT IN ('unknown','unread','reading','completed','planned','abandoned')) THEN RAISE EXCEPTION 'Invalid reading state'; END IF;
 IF p_action='category' AND NOT EXISTS(SELECT 1 FROM public.library_options WHERE kind='category' AND name=p_value) THEN RAISE EXCEPTION 'Invalid category'; END IF;
 FOR b IN SELECT * FROM public.books WHERE content_id=ANY(p_ids) ORDER BY content_id FOR UPDATE LOOP
  IF p_action='delete' THEN
   DELETE FROM public.contents WHERE id=b.content_id AND content_type='book';
   DELETE FROM public.contents WHERE (id=b.review_id AND content_type='book_review') OR (id=b.analysis_id AND content_type='book_analysis');
  ELSIF p_action IN ('publish','unpublish') THEN
   v:=p_action='publish';
   UPDATE public.contents SET is_published=v WHERE id=b.content_id AND content_type='book';
   UPDATE public.contents SET is_published=v AND nullif(trim(b.review),'') IS NOT NULL WHERE id=b.review_id AND content_type='book_review';
   UPDATE public.contents SET is_published=v AND nullif(trim(b.analysis),'') IS NOT NULL WHERE id=b.analysis_id AND content_type='book_analysis';
  ELSIF p_action='owned' THEN UPDATE public.books SET owned=CASE WHEN p_value='unknown' THEN NULL ELSE p_value::boolean END WHERE content_id=b.content_id;
  ELSIF p_action='reading' THEN UPDATE public.books SET reading_status=p_value WHERE content_id=b.content_id;
  ELSIF p_action='category' THEN
   IF NOT EXISTS(SELECT 1 FROM unnest(string_to_array(coalesce(b.category,''),',')) AS t(x) WHERE lower(trim(x))=lower(p_value)) THEN
    UPDATE public.books SET category=concat_ws(', ',nullif(trim(b.category),''),p_value) WHERE content_id=b.content_id;
   END IF;
  END IF;
  n:=n+1;
 END LOOP;
 RETURN n;
END; $$;
REVOKE ALL ON FUNCTION public.manage_library_books(uuid[],text,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.manage_library_books(uuid[],text,text) TO authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;
