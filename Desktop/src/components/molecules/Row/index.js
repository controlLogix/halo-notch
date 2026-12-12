function row(...children) {
  const el = node("div", undefined, "row");
  el.append(...children);
  return el;
}
