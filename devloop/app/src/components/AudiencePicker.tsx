import { Users } from "lucide-react";
import { AGES, type Audience, type Age } from "../audience";
import { useLanguage } from "../language";

/** Who the game is for: an age range and, optionally, a short note. */
export function AudiencePicker({ value, onChange, withNote = true, disabled = false }: { value: Audience; onChange: (next: Audience) => void; withNote?: boolean; disabled?: boolean }) {
  const { t } = useLanguage();
  return (
    <div className="flex flex-col gap-2 sm:flex-row sm:items-center">
      <label className="flex items-center gap-2 text-sm text-zinc-700 dark:text-zinc-300">
        <Users className="h-4 w-4 text-zinc-400" />
        <span className="shrink-0">{t("audience.label")}</span>
        <select className="input py-1" value={value.age} disabled={disabled} onChange={(e) => onChange({ ...value, age: e.target.value as Age })}>
          {AGES.map((age) => (
            <option key={age} value={age}>
              {t(`audience.age.${age}`)}
            </option>
          ))}
        </select>
      </label>
      {withNote && (
        <input className="input flex-1 py-1" maxLength={150} placeholder={t("audience.note")} value={value.note} disabled={disabled} onChange={(e) => onChange({ ...value, note: e.target.value })} />
      )}
    </div>
  );
}
