export const percent = (value: number | null | undefined) =>
  value === null || value === undefined ? "—" : `${(value * 100).toFixed(1)}%`;

export const number = (value: number | null | undefined) =>
  value === null || value === undefined ? "—" : value.toLocaleString("pt-BR");

export const minutes = (value: number | null | undefined) =>
  value === null || value === undefined ? "—" : `${value.toFixed(1)} min`;

export const usd = (value: number) =>
  value.toLocaleString("en-US", { style: "currency", currency: "USD", maximumFractionDigits: value < 100 ? 2 : 0 });

export const timeAgo = (iso: string) => {
  const seconds = Math.max(0, Math.round((Date.now() - new Date(iso).getTime()) / 1000));
  if (seconds < 60) return "agora";
  if (seconds < 3600) return `há ${Math.round(seconds / 60)} min`;
  return `há ${Math.round(seconds / 3600)} h`;
};

// "Marco atual: **M2 (salvar e construir)**. M1 validado..." -> "M2 (salvar e construir)"
export const milestoneLabel = (line: string | null | undefined) => {
  if (!line) return null;
  const bold = /\*\*(.+?)\*\*/.exec(line);
  if (bold) return bold[1];
  return line.replace(/^(Marco atual|Fase):\s*/, "").split(/\.\s/)[0];
};
