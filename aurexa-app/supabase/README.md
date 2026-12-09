# Aurexa backend setup (Supabase)

## What this milestone prepares
The migration creates the core data model for:
- Partner schools and a private school-code hash.
- A public school-name directory (school codes are never exposed).
- User profiles and school memberships for school admins, teachers and students.
- Pending student registration requests.
- Class- and school-scoped learning resources.
- Row Level Security (RLS) policies for the main access boundaries.

## Before connecting a live backend
1. Create a Supabase project from the official Supabase dashboard.
2. Review the current Free plan limits, region/data-residency options, backup/pausing rules and applicable child-data/privacy requirements.
3. Keep the project URL and anon/publishable key for the frontend environment only. NEVER put the service_role key in GitHub or browser code.
4. In SQL Editor, review and run `migrations/001_initial_schema.sql`.
5. Configure an Aurexa administrator securely using Supabase Auth app_metadata (not user-editable user_metadata).
6. Deploy trusted Edge Functions for student registration, school-code verification, school approval and account provisioning.
7. Configure authentication and recovery appropriate for pupils who may not have personal email addresses. Prefer school-issued credentials or a verified guardian/school channel; do not rely on a short PIN alone.
8. Test with dummy schools and dummy student accounts before any real student information is collected.

## Registration flow to implement
1. Student selects/enters school name and supplies the school code plus name, class, section and roll number.
2. Edge Function verifies the code against the private school record and checks that the school is active.
3. Function creates a pending registration request. No student learning access is granted yet.
4. An authorised school admin verifies the student against the school's roster.
5. After approval, a trusted function provisions the student login and an active membership for exactly that school/class/section/roll.
6. Every resource request is checked by database RLS. Hiding a class in the UI is not an access-control measure.

## Current limitations
- This repository change only prepares the schema and setup notes. It does not create a Supabase project, deploy functions, configure secrets, or activate login.
- Student account credential method must be finalised before enabling production sign-in. A 4–6 digit PIN by itself is not sufficiently strong for a public internet login.
- The current frontend remains a preview until Supabase URL/key and the trusted functions are connected and tested.
