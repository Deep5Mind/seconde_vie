// Champ de recherche à choix multiples : on tape, on choisit, la valeur devient une étiquette.
document.querySelectorAll('.choix').forEach(function (zone) {
  var champ = zone.querySelector('input[type=text]'), liste = zone.querySelector('.choix-liste');
  var valeurs = zone.querySelector('.choix-valeurs'), source = zone.querySelector('script');
  var fixes = source ? JSON.parse(source.textContent) : null, attente = null, tour = 0;

  function simple(t) { return t.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase(); }
  function deja(id) {
    return Array.prototype.some.call(valeurs.querySelectorAll('input'), function (i) { return i.value === String(id); });
  }
  function fermer() { liste.hidden = true; liste.textContent = ''; }
  function ajouter(x) {
    var e = document.createElement('span'), i = document.createElement('input'), b = document.createElement('button');
    e.className = 'choix-valeur'; e.textContent = x.nom;
    i.type = 'hidden'; i.name = zone.dataset.nom; i.value = x.id;
    b.type = 'button'; b.textContent = '×'; b.setAttribute('aria-label', 'Retirer ' + x.nom);
    e.append(i, b); valeurs.append(e);
    champ.value = ''; fermer(); champ.focus();
  }
  function montrer(propositions) {
    liste.textContent = '';
    propositions.filter(function (x) { return !deja(x.id); }).slice(0, 8).forEach(function (x) {
      var li = document.createElement('li'), b = document.createElement('button');
      b.type = 'button'; b.textContent = x.nom;
      b.addEventListener('click', function () { ajouter(x); });
      li.append(b); liste.append(li);
    });
    if (!liste.children.length) {
      var vide = document.createElement('li'); vide.className = 'choix-vide'; vide.textContent = 'Aucun résultat'; liste.append(vide);
    }
    liste.hidden = false;
  }
  function chercher() {
    var q = champ.value.trim(), numero = ++tour;
    if (q.length < (fixes ? 1 : 2)) { fermer(); return; }
    if (fixes) {
      var s = simple(q);
      montrer(fixes.filter(function (x) { return simple(x.nom).indexOf(s) >= 0; })
        .sort(function (a, b) { return (simple(a.nom).indexOf(s) > 0) - (simple(b.nom).indexOf(s) > 0); }));
      return;
    }
    fetch(zone.dataset.adresse + '?q=' + encodeURIComponent(q))
      .then(function (r) { return r.json(); })
      .then(function (l) { if (numero === tour) montrer(l); }, fermer);
  }
  champ.addEventListener('input', function () { clearTimeout(attente); attente = setTimeout(chercher, fixes ? 0 : 200); });
  champ.addEventListener('keydown', function (e) {
    var premier = liste.querySelector('button');
    if (e.key === 'Enter') { e.preventDefault(); if (premier && !liste.hidden) premier.click(); }
    if (e.key === 'ArrowDown' && premier) { e.preventDefault(); premier.focus(); }
    if (e.key === 'Escape') fermer();
  });
  valeurs.addEventListener('click', function (e) { if (e.target.tagName === 'BUTTON') e.target.parentNode.remove(); });
  document.addEventListener('click', function (e) { if (!zone.contains(e.target)) fermer(); });
});
