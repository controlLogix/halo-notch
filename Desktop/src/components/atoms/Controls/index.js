function node(tag, text, cls) {
  const el = document.createElement(tag);
  if (text !== undefined) el.textContent = text;
  if (cls) el.className = cls;
  return el;
}
function button(text, handler) {
  const el = node("button", text);
  el.onclick = handler;
  return el;
}
function input(placeholder, value = "") {
  const el = node("input");
  el.placeholder = placeholder;
  el.value = value;
  return el;
}
function img(src, cls) {
  const el = node("img", undefined, cls);
  el.src = src;
  return el;
}
