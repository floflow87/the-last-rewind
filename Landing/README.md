# thelastrewind.com

Site vitrine statique (HTML/CSS/JS, sans build) de *The Last Rewind - The Lost of Ashes City*.

- Aperçu local : `python -m http.server 8743` puis http://127.0.0.1:8743
- Lien de la démo : constante `DEMO_URL` en haut de `js/site.js`. Tant qu'elle est vide, les boutons « Jouer » mènent à la fin de page.
- Images : `python tools/prep_assets.py <dossier_captures>` (voir DESIGN.md).
- Mise en ligne : n'importe quel hébergement statique (Render Static Site, Netlify, GitHub Pages), dossier racine = ce dossier, domaine www.thelastrewind.com.
