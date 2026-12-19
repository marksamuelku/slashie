// On a narrow phone the links row scrolls, and browsers leave a partly visible link where it is when
// it takes focus.
document.querySelector(".links").addEventListener("focusin", (e) => e.target.scrollIntoView({ block: "nearest", inline: "nearest" }));
