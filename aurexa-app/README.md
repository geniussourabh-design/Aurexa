# Aurexa Learning App — Foundation Preview

This folder contains the first responsive Progressive Web App interface for Aurexa Learning House.

## Included
- Aurexa-branded mobile-first home screen.
- Student self-registration UI with student name, school name, school code, class, section, roll number and PIN.
- Student sign-in UI.
- Teacher Zone and School Zone entry points.
- PWA manifest, service worker and SVG app icon.

## Preview only — not production authentication
Authentication, school-code verification, registration storage, teacher accounts and class-based authorization are not implemented. Forms only perform browser-side validation and do not save or transmit student details. Do not use this preview to collect real student data.

## Production work still required
1. Configure a backend after reviewing free-tier limits and privacy/data-residency needs.
2. Create verified partner-school records and unique school codes.
3. Implement secure authentication; never store student PINs in plain text.
4. Enforce school/class permissions server-side and in database policies.
5. Add school/parent consent and a child-appropriate privacy notice before collecting student data.
6. Add teacher roster import, admin workflows, audit logs, backups and rate limiting.
7. Test installation and accessibility on Android/iOS.

After merge and GitHub Pages setup, the app will be served from /aurexa-app/.
