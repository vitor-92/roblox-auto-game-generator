import clsx from "clsx";
import { useEffect, useState } from "react";
import logo from "./assets/logo.png";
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

export type Page = "home" | "pricing" | "download" | "signin" | "account" | "terms" | "privacy" | "admin" | "start";

export function parsePage(hash: string): Page {
  const name = hash.replace(/^#\/?/, "").split(/[/?]/)[0];
  return (["pricing", "download", "signin", "account", "terms", "privacy", "admin", "start"] as const).find((p) => p === name) ?? "home";
}

function usePage(): Page {
  const [page, setPage] = useState(() => parsePage(window.location.hash));
  useEffect(() => {
    const update = () => {
      setPage(parsePage(window.location.hash));
      window.scrollTo({ top: 0 });
    };
    window.addEventListener("hashchange", update);
    return () => window.removeEventListener("hashchange", update);
  }, []);
  return page;
}

export function App() {
  const page = usePage();
  const { t, language, setLanguage } = useLanguage();
  const links: { page: Page; label: string; href: string }[] = [
    { page: "home", label: t("nav.product"), href: "#/" },
    { page: "pricing", label: t("nav.pricing"), href: "#/pricing" },
    { page: "download", label: t("nav.download"), href: "#/download" },
    { page: "start", label: t("nav.start"), href: "#/start" },
  ];
  const account = signedIn() ? { label: t("nav.account"), href: "#/account" } : { label: t("nav.signin"), href: "#/signin" };

  return (
    <div className="flex min-h-screen flex-col">
      <header className="sticky top-0 z-20 border-b border-zinc-200 bg-white/85 backdrop-blur dark:border-zinc-800 dark:bg-zinc-950/85">
        <nav className="mx-auto flex h-16 max-w-6xl items-center gap-2 px-4 sm:px-6">
          <a href="#/" className="mr-auto flex items-center gap-2.5 font-semibold text-zinc-900 dark:text-zinc-50">
            <img src={logo} alt="" className="h-9 w-9 dark:hidden" />
            <img src={logoOnDark} alt="" className="hidden h-9 w-9 dark:block" />
            PilotBlox
          </a>
          {links.map((link) => (
            <a
              key={link.page}
              href={link.href}
              className={clsx(
                "hidden rounded-lg px-3 py-2 text-sm sm:block",
                page === link.page ? "text-zinc-900 dark:text-zinc-50" : "text-zinc-600 hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100",
              )}
            >
              {link.label}
            </a>
          ))}
          <a href={account.href} className="btn-primary">
            {account.label}
          </a>
        </nav>
      </header>
      <main className="flex-1">
        {page === "home" && <Home />}
        {page === "pricing" && <Pricing />}
        {page === "download" && <Download />}
        {page === "signin" && <SignIn />}
        {page === "account" && <Account />}
        {page === "terms" && <Legal kind="terms" />}
        {page === "admin" && <Admin />}
        {page === "start" && <Start />}
        {page === "privacy" && <Legal kind="privacy" />}
      </main>
      <footer className="border-t border-zinc-200 dark:border-zinc-800">
        <div className="mx-auto flex max-w-6xl flex-col gap-4 px-4 py-8 text-sm text-zinc-500 sm:flex-row sm:items-center sm:px-6">
          <div className="flex gap-4 sm:hidden">
            {links.map((link) => (
              <a key={link.page} href={link.href} className="hover:text-zinc-900 dark:hover:text-zinc-100">
                {link.label}
              </a>
            ))}
          </div>
          <p className="sm:mr-auto">{t("footer.independent")}</p>
          <a href="#/terms" className="hover:text-zinc-900 dark:hover:text-zinc-100">
            {t("legal.terms")}
          </a>
          <a href="#/privacy" className="hover:text-zinc-900 dark:hover:text-zinc-100">
            {t("legal.privacy")}
          </a>
          <label className="flex items-center gap-2">
            {t("footer.language")}
            <select className="input py-1" value={language} onChange={(e) => setLanguage(e.target.value as Language)}>
              {LANGUAGES.map((l) => (
                <option key={l} value={l}>
                  {LANGUAGE_NAMES[l]}
                </option>
              ))}
            </select>
          </label>
        </div>
      </footer>
    </div>
  );
}
