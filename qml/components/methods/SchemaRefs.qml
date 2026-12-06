pragma Singleton
import QtQuick

// The fields of the config schema that refer to something defined elsewhere
// (`x-ref`, qml/config/schema/annotations.yaml): where they are, read from the built
// schema. No file access, processes or services.
QtObject {
  id: root

  // The fields of kind `kind` in `schema` (the built config schema):
  // [{ path, field, many, key, when, usedBy, name, nameLabels }], `path` the
  // keys from the config's root to the list of items (["Keybinds", "binds"]),
  // `field` the keys from an item to the field (["window", "special", "id"]:
  // nested objects are walked, arrays of objects aren't), `many` whether the
  // field is an array of ids (the `x-ref` on the array), `key` the field's keys
  // joined by ".", the rest the `x-ref`'s (`name` is a key of the item itself,
  // `when` is over the keys of the field's own object). Found in the lists
  // directly under a section or a nested object (not in lists inside lists, so
  // Keybinds' saved presets aren't sites), in schema order.
  // An `x-ref` with `nested: true` is also found in lists inside items and in
  // the options of a `oneOf` item (a bar's widgets, a page's modules): its
  // `path` marks each list stepped through with "[]" (["Bars", "items", "[]",
  // "widgets", "left"]), and its site gains `type` (the option's `type`
  // const, else "") and `sectionTitle` (the section's schema title, which
  // names the place when no list item does).
  function sites(schema, kind) {
    const out = [];
    const resolve = node => {
      const ref = node?.$ref;
      if (!ref)
        return node;
      const base = schema?.definitions?.[ref.replace("#/definitions/", "")];
      return base ? Object.assign({}, base, node) : node;
    };
    // `only` counts the nested refs alone
    const fieldsOf = (node, item, path, prefix, type, only) => {
      const properties = resolve(node)?.properties ?? {};
      Object.keys(properties).forEach(name => {
        const prop = resolve(properties[name]);
        const ref = prop?.["x-ref"];
        const field = prefix.concat([name]);
        if (ref?.kind === kind) {
          if (only && !ref.nested)
            return;
          out.push(Object.assign({
            "path": path,
            "field": field,
            "many": prop.type === "array",
            "key": field.join("."),
            "when": ref.when ?? ({}),
            "usedBy": ref.usedBy ?? "",
            "name": ref.name ?? "",
            "nameLabels": resolve(item)?.properties?.[ref.name]?.["x-enumLabels"] ?? ({})
          }, ref.nested ? {
            "type": type,
            "sectionTitle": resolve(schema?.properties?.[path[0]])?.title ?? ""
          } : {}));
        } else if (prop?.type === "object" && prop.properties)
          fieldsOf(prop, item, path, field, type, only);
      });
    };
    // The list at `path` of `items`: its fields, then the lists inside its
    // items (`inner`: the list is itself inside an item, so only nested refs)
    function inList(items, path, inner) {
      const item = resolve(items);
      const options = item?.oneOf ? item.oneOf.map(resolve) : [item];
      options.forEach(option => {
        const type = item?.oneOf ? option?.properties?.type?.const ?? "" : "";
        fieldsOf(option, option, path, [], type, inner || !!item?.oneOf);
        walk(option, path.concat(["[]"]), true);
      });
    }
    function walk(node, path, inner) {
      const properties = resolve(node)?.properties ?? {};
      Object.keys(properties).forEach(key => {
        const prop = resolve(properties[key]);
        if (prop?.type === "array")
          inList(prop.items, path.concat([key]), inner);
        else if (prop?.properties)
          walk(prop, path.concat([key]), inner);
      });
    }
    walk(schema, [], false);
    return out;
  }

  // The ids the config refers to, from `sites`: [{ id, usedBy, name,
  // translate, place }] for each id held by each item of `config` whose field's
  // object `when` matches: a string field's non-empty value, or each non-empty
  // string of an array field. `usedBy` is the source text of the reason,
  // `name` what it names (the item's `name` key, an empty one falling back to
  // its `id`, or the field's `x-enumLabels` entry, `translate` then true, as
  // source text). A nested site (a "[]" in its `path`) skips items whose
  // `type` isn't its `type` and is named by the outermost list item it sits in,
  // or by its `sectionTitle` (`translate` true) when it sits in none. `place` is
  // the referring item's grid place ({x, y, w, h}), `null` for a bar widget.
  function references(config, sites) {
    const out = [];
    (sites ?? []).forEach(site => {
      // The lists at the site's path, each with its outermost item
      let lists = [
        {
          "items": config
        }
      ];
      for (const key of site.path) {
        const next = [];
        lists.forEach(list => {
          if (key !== "[]")
            next.push({
              "items": list.items?.[key],
              "outer": list.outer
            });
          else
            (Array.isArray(list.items) ? list.items : []).forEach(item => next.push({
                "items": item,
                "outer": list.outer ?? item
              }));
        });
        lists = next;
      }
      lists.forEach(list => {
        if (!Array.isArray(list.items))
          return;
        const bySection = list.outer === undefined && site.sectionTitle !== undefined;
        list.items.forEach(item => {
          if (site.type && item?.type !== site.type)
            return;
          let parent = item;
          for (const key of site.field.slice(0, -1))
            parent = parent?.[key];
          const value = parent?.[site.field[site.field.length - 1]];
          if (!SchemaLayout.showIfHolds(site.when, key => parent?.[key]))
            return;
          const holder = list.outer ?? item;
          const raw = bySection ? site.sectionTitle : String(holder?.[site.name] ?? "") || String(holder?.id ?? "");
          const label = bySection ? raw : site.nameLabels?.[raw];
          (site.many ? (Array.isArray(value) ? value : []) : [value]).forEach(id => {
            if (typeof id !== "string" || id === "")
              return;
            out.push({
              "id": id,
              "usedBy": site.usedBy,
              "name": label ?? raw,
              "translate": label !== undefined,
              "place": item?.place ?? null
            });
          });
        });
      });
    });
    return out;
  }
}
