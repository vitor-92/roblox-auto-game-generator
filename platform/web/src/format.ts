export const percent = (value: number | null | undefined) =>
  value === null || value === undefined ? "—" : `${(value * 100).toFixed(1)}%`;

export const number = (value: number | null | undefined) =>
  value === null || value === undefined ? "—" : value.toLocaleString("pt-BR");

export const minutes = (value: number | null | undefined) =>
  value === null || value === undefined ? "—" : `${value.toFixed(1)} min`;

export const STATUS_LABEL: Record<string, string> = {
  empty: "Vazio",
  planned: "Planejado",
  building: "Construindo",
  "private-test": "Teste privado",
  live: "No ar",
  dead: "Encerrado",
};
