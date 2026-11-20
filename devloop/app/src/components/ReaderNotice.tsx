import { BookOpen } from "lucide-react";
import type { LicenseStatus } from "../core";
import { useLanguage } from "../language";
import { Card, CardBody, CardHeader } from "../ui";

/** Reader mode (F4.6): what still works and why the rest is off. */
export function ReaderNotice({ reason }: { reason: LicenseStatus["reason"] }) {
  const { t } = useLanguage();
  return (
    <Card>
      <CardHeader title={t("license.reader.title")} description={t(`license.reader.${reason ?? "invalid"}`)} icon={BookOpen} />
      <CardBody>
        <p className="text-sm text-zinc-600 dark:text-zinc-400">{t("license.reader.keeps")}</p>
      </CardBody>
    </Card>
  );
}
