# OBSIDRYN CAPITAL TRUST — Test Banking Workspace

Software test environment only. This is not a licensed bank, does not issue real bank accounts, and is not connected to live banking or payment rails. All balances and credits are simulated.

## Configure
1. Copy `.env.example` to `.env.local`.
2. Set `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` (the project's publishable key).
3. Run `npm install`, then `npm run dev`.

## Included

- Saved beneficiaries and atomic internal USD test transfers.
- Transfer receipts and separate sender/recipient ledger entries.
- Admin-only test-account freeze and reactivation controls.
- Print-to-PDF statements using the browser print dialog.
- Private customer KYC uploads with staff-only compliance review.

- Customer email/password authentication.
- Customer profile, account application, and private KYC upload.
- USD test account and transaction dashboard.
- CSV statement export.
- Staff-protected admin portal with application review, test-account provisioning, and admin-only test credits.
- Test credits create a transaction, ledger entry, balance update, and audit event atomically.
- RLS customer isolation; customers cannot write account balances or transaction records.

## Assign the first administrator
After the owner registers, use the Supabase SQL editor as project owner to grant that specific user's UUID the admin role:
```sql
insert into private.staff_members (user_id, staff_role)
select id, 'admin' from auth.users where email = 'YOUR_OWNER_EMAIL'
on conflict (user_id) do update set staff_role = excluded.staff_role;
```
Replace the email with the owner's actual sign-in email. Do not grant admin to an untrusted user.

Never put a service-role key in client code. Use synthetic test data only.


## Database migrations

The Supabase project has the following additional migrations for this workspace:

- `20261217151140_test_transfers_beneficiaries_and_account_controls.sql`
- `20261217151203_beneficiary_account_display_fields.sql`
- `20261217151605_consolidate_owner_and_staff_read_policies.sql`
- `20261217151636_move_privileged_functions_to_private_schema.sql`

These create customer-owned beneficiary records, test transfer records, atomic transfer posting, and administrator account status controls. All functions validate the authenticated actor; privileged implementations live in the non-exposed `private` schema behind `SECURITY INVOKER` API wrappers; all money-like amounts remain test-only. Owner and staff read policies are consolidated to avoid redundant permissive policies.

## Build checks
GitHub Actions runs TypeScript validation and a Next.js production build on pushes to `main`.

## Deploy to Cloudflare Pages

This app is a browser-rendered Supabase client, so it is configured for Next.js static export.

1. Create a Cloudflare Pages project named `obsidryn-capital-trust` and connect this GitHub repository, or use the workflow below.
2. In Cloudflare Pages, set the production environment variables:
   - `NEXT_PUBLIC_SUPABASE_URL`
   - `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`
3. In GitHub repository Settings → Secrets and variables → Actions, add:
   - `CLOUDFLARE_API_TOKEN` with permission to deploy Pages.
   - `CLOUDFLARE_ACCOUNT_ID` for the Cloudflare account.
4. The deployment workflow builds the app and uploads the `out/` directory when changes are pushed to `main`.

The Cloudflare project must exist before the first automated deployment. Never add a Supabase service-role key to browser environment variables.
