// The code screen's file tree, built from the flat list the core sends.
import type { ChangeKind } from "./core";

export type TreeNode = { name: string; path: string; children: TreeNode[] | null; size: number };

/** Folders first, then files, each sorted by name, case-insensitive. */
export function buildTree(files: { path: string; size: number }[]): TreeNode[] {
  const root: TreeNode = { name: "", path: "", children: [], size: 0 };
  for (const file of files) {
    const parts = file.path.split("/");
    let node = root;
    parts.forEach((part, index) => {
      const path = parts.slice(0, index + 1).join("/");
      const last = index === parts.length - 1;
      let child = node.children?.find((c) => c.name === part && (c.children === null) === last);
      if (!child) {
        child = { name: part, path, children: last ? null : [], size: last ? file.size : 0 };
        node.children?.push(child);
      }
      node = child;
    });
  }
  const sort = (nodes: TreeNode[]) => {
    nodes.sort((a, b) => (a.children === null ? 1 : 0) - (b.children === null ? 1 : 0) || a.name.localeCompare(b.name, undefined, { sensitivity: "base" }));
    for (const node of nodes) if (node.children) sort(node.children);
    return nodes;
  };
  return sort(root.children ?? []);
}

/** Folders holding at least one changed file, so the tree can mark them. */
export function changedFolders(changes: { path: string }[]): Set<string> {
  const folders = new Set<string>();
  for (const change of changes) {
    const parts = change.path.split("/");
    for (let i = 1; i < parts.length; i++) folders.add(parts.slice(0, i).join("/"));
  }
  return folders;
}

/** The letter VS Code shows next to a changed file. */
export const CHANGE_LETTER: Record<ChangeKind, string> = { added: "A", modified: "M", deleted: "D", renamed: "R" };
