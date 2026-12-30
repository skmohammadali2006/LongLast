(() => {
  const toggle=document.getElementById("menuToggle");
  const nav=document.getElementById("mainNav");
  if(toggle&&nav){
    toggle.addEventListener("click",()=>{
      const open=nav.classList.toggle("open");
      toggle.setAttribute("aria-expanded",String(open));
      toggle.setAttribute("aria-label",open?"Close menu":"Open menu");
    });
    nav.querySelectorAll("a").forEach(link=>link.addEventListener("click",()=>{
      nav.classList.remove("open");
      toggle.setAttribute("aria-expanded","false");
      toggle.setAttribute("aria-label","Open menu");
    }));
    document.addEventListener("keydown",event=>{
      if(event.key==="Escape"){
        nav.classList.remove("open");
        toggle.setAttribute("aria-expanded","false");
      }
    });
  }
  const year=document.getElementById("year");
  if(year)year.textContent=String(new Date().getFullYear());
})();