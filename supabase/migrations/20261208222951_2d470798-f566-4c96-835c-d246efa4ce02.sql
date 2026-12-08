CREATE OR REPLACE FUNCTION public.grant_access_on_enrollment()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _email text := lower(trim(NEW.email)); _course_id uuid;
BEGIN
  IF NEW.status <> 'enrolled' OR _email IS NULL OR _email = '' THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' AND OLD.status = 'enrolled' AND OLD.variant_id IS NOT DISTINCT FROM NEW.variant_id AND OLD.email = NEW.email THEN RETURN NEW; END IF;
  IF NEW.variant_id IS NOT NULL THEN
    INSERT INTO variant_allowed_emails (variant_id, email)
    SELECT NEW.variant_id, _email WHERE NOT EXISTS (
      SELECT 1 FROM variant_allowed_emails WHERE variant_id = NEW.variant_id AND lower(email) = _email);
  ELSE
    SELECT id INTO _course_id FROM courses
    WHERE active AND trim(both from replace(title, chr(8207), '')) = trim(both from replace(NEW.course, chr(8207), ''))
    LIMIT 1;
    IF _course_id IS NOT NULL THEN
      INSERT INTO course_allowed_emails (course_id, email)
      SELECT _course_id, _email WHERE NOT EXISTS (
        SELECT 1 FROM course_allowed_emails WHERE course_id = _course_id AND lower(email) = _email);
    END IF;
  END IF;
  RETURN NEW;
END $$;
REVOKE EXECUTE ON FUNCTION public.grant_access_on_enrollment() FROM public, anon, authenticated;
DROP TRIGGER IF EXISTS grant_access_on_enrollment ON public.registrations;
CREATE TRIGGER grant_access_on_enrollment AFTER INSERT OR UPDATE OF status, email, variant_id ON public.registrations
FOR EACH ROW EXECUTE FUNCTION public.grant_access_on_enrollment();