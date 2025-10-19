-- Fix ambiguous column reference in generate_room_code function
-- This fixes the error: column reference "code" is ambiguous

CREATE OR REPLACE FUNCTION generate_room_code()
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  new_code text;
  exists_check boolean;
  attempts integer := 0;
  max_attempts integer := 100;
BEGIN
  LOOP
    -- Generate 6 character code using random characters
    new_code := upper(substring(md5(random()::text) from 1 for 6));
    
    -- Check if code already exists (using qualified column name to avoid ambiguity)
    SELECT EXISTS(SELECT 1 FROM rooms WHERE rooms.code = new_code) INTO exists_check;
    
    -- If code doesn't exist, return it
    IF NOT exists_check THEN
      RETURN new_code;
    END IF;
    
    -- Prevent infinite loop
    attempts := attempts + 1;
    IF attempts >= max_attempts THEN
      -- Fallback to timestamp-based code
      new_code := upper(substring(md5(extract(epoch from now())::text || random()::text) from 1 for 6));
      RETURN new_code;
    END IF;
  END LOOP;
END;
$$;