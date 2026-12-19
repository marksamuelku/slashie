// On a narrow phone the links row scrolls, and browsers leave a partly visible link where it is when
// it takes focus. Keyboard focus only: scrolling on a press moves the link out from under the pointer
// before the click.
document.querySelector(".links").addEventListener("focusin", (e) => {
  if (e.target.matches(":focus-visible")) e.target.scrollIntoView({ block: "nearest", inline: "nearest" });
});
