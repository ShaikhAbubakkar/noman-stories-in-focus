# Noman Stories In Focus

Build a responsive blogging website called Noman Shaikh

DESIGN (follow the attached screenshots for style only; no copied logos, text or images)
Late-1990s/early-2000s web portal, like old MSN and telegraph.co.uk:
- Dense, fixed-width (about 1000px) 3-column layout: left nav links, centre stories, right sidebar boxes
- Thin red utility bar (login, subscribe, date), deep blue masthead with large logo and search
- Bordered modules with solid navy header bars, pale yellow/blue highlight boxes
- Verdana/Tahoma, small but readable text, blue underlined-on-hover links
- Square corners, small thumbnails beside headlines. No gradient heroes, large shadows, rounded cards or animations
- On mobile, stack to one column and collapse the left nav

PAGES
- Home: lead stories, latest posts, sidebar with popular posts, latest chart and photos
- Blog (posts of any length): list with categories, search, pagination
- Data: posts with interactive charts (Recharts) in matching retro style
- Photos: thumbnail gallery with lightbox and captions
- About, Contact (form saved to database)
- Post page: content, author, date, comments

ACCESS AND ACCOUNTS (Supabase)
- All content is public, no paywall
- Signing up (email + password, email verification) also subscribes to the newsletter
- Only signed-in, verified subscribers can comment; others see "Subscribe to comment"
- Signed-out visitors get a closable subscribe popup once per browser session, with a "Log in" link
- Users can unsubscribe (via account page or email link) and keep their account

ADMIN (admin role only)
- Create, edit, draft and publish Blog, Data and Photo posts
- Upload images; enter chart data manually or by CSV
- Moderate comments, view contact messages and subscribers
- Compose and send newsletters to subscribed users (Resend)

Enforce all permissions with row-level security, not only in the UI. Add a few sample posts, charts and photos.

This project was built with [Lovable](https://lovable.dev).

## Build with Lovable

Continue developing this project in the [Lovable editor](https://lovable.dev/projects/5d6eb629-2976-45c3-b9b1-a809847142ab).

- **Ship faster**: describe what you want to build and Lovable handles the code.
- **Stay in sync**: every change made in Lovable is committed straight to this repository.
- **Full ownership**: this code is yours. Push to `main` on GitHub and your changes sync back into Lovable, ready for your next prompt.

## Development

Prefer working locally? You need Node.js and npm — [install with nvm](https://github.com/nvm-sh/nvm#installing-and-updating).

```sh
git clone <this-repository-url>
cd <repository-name>
npm i
npm run dev
```
