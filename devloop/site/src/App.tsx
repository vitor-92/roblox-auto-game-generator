import clsx from "clsx";
import { Menu, X } from "lucide-react";
import { useEffect, useState } from "react";
import logoOnDark from "./assets/logo-on-dark.png";
import { LANGUAGE_NAMES, LANGUAGES, type Language } from "./i18n";
import { signedIn } from "./api";
import { useLanguage } from "./language";
import { Account } from "./pages/Account";
import { Download } from "./pages/Download";
import { Home } from "./pages/Home";
import { Admin } from "./pages/Admin";
import { Start } from "./pages/Start";
import { Legal } from "./pages/Legal";
import { Pricing } from "./pages/Pricing";
import { SignIn } from "./pages/SignIn";
import { Checkout } from "./pages/Checkout";
import { leaveCheckout, transactionFrom } from "./paddle";

export type Page = "home" | "pricing" | "download" | "signin" | "account" | "terms" | "privacy" | "admin" | "start";

export function parsePage(hash: string): Page {
  const name = hash.replace(/^#\/?/, "").split(/[/?]/)[0];
  return (["pricing", "download", "signin", "account", "terms", "privacy", "admin", "start"] as const).find((p) => p === name) ?? "home";
}

function usePage(): Page {
  const [page, setPage] = useState(() => parsePage(window.location.hash));
  useEffect(() => {
    const update = () => {
      const next = parsePage(window.location.hash);
      setPage(next);
      // In-page anchors (#waitlist) scroll on their own; a new page starts at the top.
      if (window.location.hash.startsWith("#/") || !window.location.hash) window.scrollTo({ top: 0 });
    };
    window.addEventListener("hashchange", update);
    return () => window.removeEventListener("hashchange", update);
  }, []);
  return page;
}

/** The site in the app's look: the dark purple of the app's side bar on top and below, zinc pages in between. */
export function App() {
  const page = usePage();
  const { t, language, setLanguage } = useLanguage();
  const [open, setOpen] = useState(false);
  // Paddle sends the buyer here with ?_ptxn=txn_... (our default payment link).
  const [transaction, setTransaction] = useState(() => transactionFrom(window.location.search));
  useEffect(() => setOpen(false), [page]);
  // Any navigation leaves the checkout (and ?_ptxn leaves the address).
  useEffect(() => {
    const update = () => setTransaction(transactionFrom(window.location.search));
    window.addEventListener("hashchange", update);
    return () => window.removeEventListener("hashchange", update);
  }, []);
  // A link to the page already in the address fires no hashchange: leave the checkout by hand.
  const navigate = (href: string) => (event: { preventDefault: () => void }) => {
    if (!transaction) return;
    event.preventDefault();
    leaveCheckout(href);
  };
  const links: { page: Page; label: string; href: string }[] = [
    { page: "home", label: t("nav.product"), href: "#/" },
    { page: "pricing", label: t("nav.pricing"), href: "#/pricing" },
    { page: "start", label: t("nav.start"), href: "#/start" },
    { page: "download", label: t("nav.download"), href: "#/download" },
  ];
  const account = signedIn() ? { label: t("nav.account"), href: "#/account" } : { label: t("nav.signin"), href: "#/signin" };

  return (
    <div className="flex min-h-screen flex-col">
      <header className="sticky top-0 z-30 border-b border-white/10 bg-indigo-950/95 text-white backdrop-blur">
        <nav className="mx-auto flex h-16 max-w-6xl items-center gap-1 px-4 sm:px-6">
          <a href="#/" onClick={navigate("#/")} className="focus-ring mr-auto flex items-center gap-2.5 rounded-lg font-semibold focus-visible:ring-offset-indigo-950">
            <img src={logoOnDark} alt="" className="h-9 w-9" />
            PilotBlox
          </a>
          {links.map((link) => (
            <a
              key={link.page}
              href={link.href}
              onClick={navigate(link.href)}
              aria-current={page === link.page ? "page" : undefined}
              className={clsx(
                "focus-ring hidden rounded-lg px-3 py-2 text-sm transition-colors focus-visible:ring-offset-indigo-950 md:block",
                page === link.page ? "bg-white/10 font-medium text-white" : "text-indigo-100/75 hover:bg-white/5 hover:text-white",
              )}
            >
              {link.label}
            </a>
          ))}
          <a href={account.href} onClick={navigate(account.href)} className="focus-ring ml-2 hidden h-9 items-center rounded-lg bg-brand-yellow px-4 text-sm font-semibold text-zinc-950 transition-colors hover:bg-yellow-300 focus-visible:ring-offset-indigo-950 sm:inline-flex">
            {account.label}
          </a>
          <button
            type="button"
            className="focus-ring ml-1 rounded-lg p-2 text-indigo-100 hover:bg-white/10 focus-visible:ring-offset-indigo-950 md:hidden"
            aria-label={t("nav.menu")}
            aria-expanded={open}
            onClick={() => setOpen((v) => !v)}
          >
            {open ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
          </button>
        </nav>
        {open && (
          <div className="border-t border-white/10 px-4 pb-4 pt-2 md:hidden">
            {[...links, { page: "account" as Page, ...account }].map((link) => (
              <a key={link.href} href={link.href} onClick={navigate(link.href)} className={clsx("block rounded-lg px-3 py-2.5 text-sm", page === link.page ? "bg-white/10 font-medium" : "text-indigo-100/80 hover:bg-white/5")}>
                {link.label}
              </a>
            ))}
          </div>
        )}
      </header>
      <main className="flex-1">
        {transaction && <Checkout transaction={transaction} />}
        {!transaction && page === "home" && <Home />}
        {!transaction && page === "pricing" && <Pricing />}
        {!transaction && page === "download" && <Download />}
        {!transaction && page === "signin" && <SignIn />}
        {!transaction && page === "account" && <Account />}
        {!transaction && page === "terms" && <Legal kind="terms" />}
        {!transaction && page === "admin" && <Admin />}
        {!transaction && page === "start" && <Start />}
        {!transaction && page === "privacy" && <Legal kind="privacy" />}
      </main>
      <footer className="bg-indigo-950 text-indigo-100/70">
        <div className="mx-auto flex max-w-6xl flex-col gap-6 px-4 py-10 text-sm sm:px-6 md:flex-row md:items-center">
          <div className="space-y-2 md:mr-auto">
            <a href="#/" className="flex items-center gap-2 font-semibold text-white">
              <img src={logoOnDark} alt="" className="h-7 w-7" />
              PilotBlox
            </a>
            <p className="max-w-md">{t("footer.independent")}</p>
          </div>
          <div className="flex flex-wrap items-center gap-x-5 gap-y-2">
            <a href="#/terms" className="hover:text-white">
              {t("legal.terms")}
            </a>
            <a href="#/privacy" className="hover:text-white">
              {t("legal.privacy")}
            </a>
            <label className="flex items-center gap-2">
              {t("footer.language")}
              <select className="rounded-lg border border-white/15 bg-indigo-900 px-2 py-1 text-sm text-white outline-none focus:ring-2 focus:ring-brand-yellow" value={language} onChange={(e) => setLanguage(e.target.value as Language)}>
                {LANGUAGES.map((l) => (
                  <option key={l} value={l}>
                    {LANGUAGE_NAMES[l]}
                  </option>
                ))}
              </select>
            </label>
          </div>
        </div>
      </footer>
    </div>
  );
}
