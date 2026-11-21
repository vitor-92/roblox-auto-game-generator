import { CheckCircle2, CreditCard, FlaskConical } from "lucide-react";
import { useEffect, useState } from "react";
import { useLanguage } from "../language";
import { isSandbox, PADDLE_CLIENT_TOKEN, startCheckout } from "../paddle";
import { Callout, Card, CardBody, CardHeader, Page, PageHeader } from "../ui";

type State = "opening" | "open" | "done" | "closed" | "failed";

/** Where Paddle sends the buyer (our default payment link): the checkout opens over this page. */
export function Checkout({ transaction }: { transaction: string }) {
  const { t } = useLanguage();
  const [state, setState] = useState<State>("opening");

  useEffect(() => {
    startCheckout((name) => {
      if (name === "checkout.loaded") setState("open");
      if (name === "checkout.completed") setState("done");
      if (name === "checkout.closed") setState((s) => (s === "done" ? s : "closed"));
    }).catch(() => setState("failed"));
  }, []);

  const reopen = () => {
    setState("opening");
    startCheckout(() => undefined)
      .then((paddle) => paddle.Checkout.open({ transactionId: transaction }))
      .catch(() => setState("failed"));
  };

  return (
    <Page width="narrow">
      <PageHeader eyebrow={t("checkout.eyebrow")} title={t("checkout.title")} />
      {isSandbox(PADDLE_CLIENT_TOKEN) && (
        <Callout tone="amber" icon={FlaskConical}>
          {t("checkout.sandbox")}
        </Callout>
      )}
      <Card>
        <CardHeader title={t(`checkout.${state}`)} icon={state === "done" ? CheckCircle2 : CreditCard} />
        <CardBody className="space-y-3 text-sm text-zinc-600 dark:text-zinc-400">
          <p>{t(`checkout.${state}.hint`)}</p>
          {(state === "closed" || state === "failed") && (
            <button type="button" className="btn-primary" onClick={reopen}>
              {t("checkout.reopen")}
            </button>
          )}
        </CardBody>
      </Card>
    </Page>
  );
}
