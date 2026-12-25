import type { ReactNode } from 'react'
import { Link, createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/privacy')({
  component: PrivacyPage,
})

function Section({ title, children }: { title: string; children: ReactNode }) {
  return (
    <section className="flex flex-col gap-2">
      <h2 className="m-0 font-display text-lg font-bold text-ink">{title}</h2>
      {children}
    </section>
  )
}

function PrivacyPage() {
  return (
    <main className="page-wrap py-6 sm:py-12">
      <article className="demo-panel mx-auto flex max-w-2xl flex-col gap-6 p-5 text-sm leading-relaxed text-ink-soft sm:p-8 [&_p]:m-0 [&_ul]:m-0 [&_ul]:list-disc [&_ul]:pl-5">
        <header>
          <h1 className="m-0 mb-1 font-display text-2xl font-extrabold text-ink">
            Apex privacy policy
          </h1>
          <p>Last updated: 25 December 2026</p>
        </header>

        <p>
          Apex is a training planner and workout timer for the web and Android,
          operated by Tomáš Kravčík, Czech Republic. This policy describes what
          the app stores and why.
        </p>

        <Section title="What we store">
          <ul>
            <li>
              Account: your email address and a one-way hash of your password.
            </li>
            <li>
              Training data: plans, activities, workout history and notes.
            </li>
            <li>
              Media: photos and videos you upload or take in the app, images you
              generate, and YouTube links you save. The camera and gallery are
              used only when you choose to add media.
            </li>
            <li>
              Assistant: your conversations with the AI assistant on the web.
            </li>
            <li>
              API tokens you create: a name, a hash and the time of last use.
            </li>
            <li>
              Reports of AI images: the reason, your note and a copy of the
              image, so that we can review it.
            </li>
          </ul>
          <p>
            Your IP address is used briefly in memory to limit repeated sign-in
            attempts. We use the data only to run the app. There are no ads and
            no analytics, and we do not sell your data.
          </p>
        </Section>

        <Section title="Where data goes">
          <ul>
            <li>
              OpenAI: when you generate an image, the activity name and
              description are sent to OpenAI. Assistant messages, and the
              training data needed to answer them, are sent to the provider of
              the model you choose (OpenAI or Anthropic).
            </li>
            <li>
              YouTube and Google: thumbnails and videos load from Google
              servers, which receive your IP address. The website also loads
              fonts from Google Fonts.
            </li>
            <li>
              Tools you connect: anything you give an API token to can read and
              change your training data until you revoke the token.
            </li>
          </ul>
        </Section>

        <Section title="Security">
          <p>
            Uploaded files are available only to signed-in users who have the
            exact file address. On Android, the sign-in token is kept in the
            system&apos;s secure storage. The website uses cookies only to keep
            you signed in.
          </p>
        </Section>

        <Section title="Keeping and deleting data">
          <p>
            Data is kept until you delete it or your account. You can delete
            your account in the app under Settings, or on the{' '}
            <Link to="/delete-account" className="font-semibold text-lagoon">
              account deletion page
            </Link>
            . Your account, training data and uploaded files are then removed
            immediately.
          </p>
        </Section>

        <Section title="Your rights">
          <p>
            You can ask for access to your data, its correction, export or
            deletion, and you can complain to the Czech Office for Personal Data
            Protection (uoou.gov.cz). Contact details are at{' '}
            <a
              href="https://iamtom.site/#contact"
              className="font-semibold text-lagoon"
            >
              iamtom.site
            </a>
            .
          </p>
        </Section>
      </article>
    </main>
  )
}
