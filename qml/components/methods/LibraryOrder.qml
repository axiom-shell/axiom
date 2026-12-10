pragma Singleton
import QtQuick

// How the editors' libraries (bar widgets, overlay modules) order their
// types: by label, or by group (the schema's `x-libraryGroups`, in order)
// and by label within each, and which of them a search finds. `labelOf`
// gives a type's shown (translated) label, `headingOf` a group's heading.
QtObject {
  id: root

  // A copy of `types` by label, in the user's locale
  function sorted(types, labelOf) {
    return (types ?? []).map(type => ({
          "type": type,
          "label": String(labelOf(type))
        })).sort((a, b) => a.label.localeCompare(b.label)).map(entry => entry.type);
  }

  // A copy of `types` by `rankOf(type)` (a number) highest first, ties by
  // label
  function ranked(types, rankOf, labelOf) {
    return (types ?? []).map(type => ({
          "type": type,
          "rank": rankOf(type),
          "label": String(labelOf(type))
        })).sort((a, b) => b.rank - a.rank || a.label.localeCompare(b.label)).map(entry => entry.type);
  }

  // The types whose shown label, type, group heading or one of its
  // `keywords` (a bar widget's, such as its old label) holds `query` (any
  // case); all of them for a blank one
  function filtered(types, query, labelOf, headingOf) {
    const q = String(query ?? "").trim().toLowerCase();
    if (q === "")
      return types ?? [];
    const has = text => String(text ?? "").toLowerCase().includes(q);
    return (types ?? []).filter(type => has(labelOf(type)) || has(type.type) || has(headingOf(type.group ?? "")) || (type.keywords ?? []).some(has));
  }

  // Sections [{ name, types }]: one per group in `groups` that has types,
  // in that order, then the types in none (name "") last. Each section's
  // types are by label, or with `keepOrder` as given.
  function grouped(types, groups, labelOf, keepOrder) {
    const known = groups ?? [];
    const byLabel = keepOrder ? (types ?? []) : root.sorted(types, labelOf);
    const sections = known.map(name => ({
          "name": name,
          "types": byLabel.filter(type => type.group === name)
        }));
    sections.push({
      "name": "",
      "types": byLabel.filter(type => !known.includes(type.group))
    });
    return sections.filter(section => section.types.length > 0);
  }

  // `types` as a library shows them: grouped, or one unnamed section by
  // label
  function sections(types, groups, labelOf, byGroup) {
    if (byGroup)
      return root.grouped(types, groups, labelOf);
    const all = root.sorted(types, labelOf);
    return all.length > 0 ? [
      {
        "name": "",
        "types": all
      }
    ] : [];
  }

  // `sections` (from sections()) as menu rows: one section flat, a row per
  // type { id: prefix + type, text: labelOf(type) }; several, a submenu row
  // per section { id: prefix + "group:" + name, text: headingOf(name),
  // submenu: rows }
  function menuItems(sections, prefix, labelOf, headingOf) {
    const rows = types => types.map(type => ({
            "id": prefix + type.type,
            "text": labelOf(type)
          }));
    if (sections.length === 1)
      return rows(sections[0].types);
    return sections.map(section => ({
          "id": prefix + "group:" + section.name,
          "text": headingOf(section.name),
          "submenu": rows(section.types)
        }));
  }
}
