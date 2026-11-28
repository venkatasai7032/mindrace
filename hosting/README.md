# Static site (`/privacy`, `/delete`)

Three pages, one stylesheet, **no JavaScript, no cookies, no external requests**. Total
weight under 20 KB, so it opens on a bad connection — which is the connection the
parents we are writing this for actually have.

| File | Serves at | Why it exists |
|---|---|---|
| `index.html` | `/` | one-paragraph description + links |
| `privacy.html` | `/privacy` | the policy Play links to (`cleanUrls` drops `.html`) |
| `delete.html` | `/delete` | **required by Google Play** for any app with accounts: a data-deletion route that works without installing the app |
| `style.css` | `/style.css` | shared, dark-mode aware, no web fonts |

## Fill these before publishing (Ctrl+F for `[`)

| Placeholder | Where | Note |
|---|---|---|
| `[LEGAL ENTITY NAME]` | all three pages | the registered company/proprietorship name |
| `[REGISTERED ADDRESS]` | all three pages | the address on the DPDP notice |
| `[GRIEVANCE PHONE]` | `privacy.html`, `delete.html` | a number a human answers |
| `<!--[[DATE]]-->` | `privacy.html` | bump the "last updated" date with every policy change |

`grievance@mindrace.in` is used everywhere as the contact — change it in all three files if
the real mailbox differs.

## Deploy (free Spark plan)

```bash
# once
npm install -g firebase-tools
firebase login
firebase use --add            # pick the project, alias it "default"

# every time
firebase deploy --only hosting
```

`firebase.json` publishes **this folder** with `cleanUrls`, so `/privacy` and `/delete`
resolve without the `.html`. Check both after deploying, on a phone, in an incognito tab:

- https://&lt;project&gt;.web.app/privacy
- https://&lt;project&gt;.web.app/delete

## Content files for Phase 8 (optional, same deploy)

`AppConfig.contentBaseUrl` expects the JSON at `https://<project>.web.app/content/`.
Copy them in just before deploying — `hosting/content/` is gitignored on purpose, so the
JSON has exactly one source of truth (`assets/content/`):

```bash
# Windows
xcopy assets\content hosting\content /Y /I
# macOS/Linux
mkdir -p hosting/content && cp assets/content/*.json hosting/content/
firebase deploy --only hosting
```

Then set `AppConfig.contentBaseUrl = 'https://<project>.web.app/content/'` and
`python tool/build_content.py --bump` before the next app release.

## Why a `mailto:` and not a form

A form on a static site has to post somewhere — Formspree, Google Forms, a Cloud
Function. Each of those is a **third-party processor** that receives a parent's email,
which means another line in the privacy policy and another thing Play asks about. The
`mailto:` link needs no processor, works offline, and leaves the parent with a copy of
their own request in their Sent folder. When Phase 7b adds Functions, this can become a
real signed-in form; until then, honesty beats plumbing.
