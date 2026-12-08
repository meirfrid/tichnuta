CREATE OR REPLACE FUNCTION public.grant_access_on_enrollment()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _email text := lower(trim(NEW.email)); _course_id uuid; _variant_id uuid := NEW.variant_id;
BEGIN
  IF NEW.status <> 'enrolled' OR _email IS NULL OR _email = '' THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' AND OLD.status = 'enrolled' AND OLD.variant_id IS NOT DISTINCT FROM NEW.variant_id AND OLD.email = NEW.email THEN RETURN NEW; END IF;
  SELECT id INTO _course_id FROM courses
  WHERE active AND trim(replace(title, chr(8207), '')) = trim(replace(NEW.course, chr(8207), '')) LIMIT 1;
  IF _variant_id IS NULL AND _course_id IS NOT NULL THEN
    SELECT v.id INTO _variant_id FROM course_variants v
    WHERE v.course_id = _course_id AND v.is_active
      AND trim(v.location) = trim(coalesce(NEW.location, ''))
      AND coalesce(NEW.time, '') LIKE '%' || v.day_of_week || '%'
      AND coalesce(NEW.time, '') LIKE '%' || v.start_time || '%'
    ORDER BY v.sort_order LIMIT 1;
  END IF;
  IF _variant_id IS NOT NULL THEN
    INSERT INTO variant_allowed_emails (variant_id, email)
    SELECT _variant_id, _email WHERE NOT EXISTS (
      SELECT 1 FROM variant_allowed_emails WHERE variant_id = _variant_id AND lower(email) = _email);
  ELSIF _course_id IS NOT NULL THEN
    INSERT INTO course_allowed_emails (course_id, email)
    SELECT _course_id, _email WHERE NOT EXISTS (
      SELECT 1 FROM course_allowed_emails WHERE course_id = _course_id AND lower(email) = _email);
  END IF;
  RETURN NEW;
END $$;
REVOKE EXECUTE ON FUNCTION public.grant_access_on_enrollment() FROM public, anon, authenticated;