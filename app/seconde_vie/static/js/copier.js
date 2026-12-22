// Boutons « Copier le lien » : l'adresse est dans l'attribut data-copier.
document.querySelectorAll('[data-copier]').forEach(function (bouton) {
  bouton.addEventListener('click', function () {
    var texte = bouton.querySelector('span'), avant = texte.textContent;
    function manuel() { window.prompt('Copiez ce lien :', bouton.dataset.copier); }
    if (!navigator.clipboard) { manuel(); return; }
    navigator.clipboard.writeText(bouton.dataset.copier).then(function () {
      texte.textContent = 'Lien copié';
      setTimeout(function () { texte.textContent = avant; }, 2000);
    }, manuel);
  });
});
