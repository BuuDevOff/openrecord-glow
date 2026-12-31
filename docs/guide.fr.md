# OR Glow : guide d'utilisation

[English](guide.md)

## Le mettre sur une source

1. Installez OR Glow et activez-le dans OpenRecord.
2. Sélectionnez une source de votre scène, puis ajoutez OR Glow à ses filtres.
3. Prenez un préréglage, ou réglez chaque partie vous-même.

L'effet suit la transparence de la source. Un logo, un texte, une caméra détourée
ou un habillage reçoit un contour de sa propre forme. Un écran, un jeu ou une
caméra n'a pas de transparence : sa forme est son rectangle.

## Réglages

| Réglage | Ce qu'il fait |
|---|---|
| Contour | À l'extérieur du bord, à l'intérieur, ou centré dessus |
| Épaisseur du contour | En pixels de la source, de 0 à 100. 0 : pas de contour |
| Douceur du contour | 0 : un trait net. 100 : il s'efface sur toute son épaisseur |
| Couleurs | Une par élément, deux selon un angle, ou toutes les teintes. Deux couleurs et toutes les teintes colorent aussi la lueur |
| Couleur du contour | Son opacité compte aussi. La première des deux couleurs |
| Seconde couleur | Avec deux couleurs |
| Angle des couleurs | 0 : de gauche à droite. 90 : de haut en bas |
| Lueur | Aucune, extérieure, intérieure, des deux côtés, ou néon |
| Taille de la lueur | En pixels, de 1 à 100 |
| Couleur de la lueur | Avec une couleur par élément. Son opacité est la force de la lueur |
| Distance de l'ombre | En pixels, de 0 à 200 |
| Direction de l'ombre | 0 : à droite. 90 : en bas. 180 : à gauche. 270 : en haut |
| Flou de l'ombre | En pixels. 0 : une ombre nette |
| Couleur et opacité de l'ombre | Une opacité de 0 enlève l'ombre |
| Marge autour de la source | En pixels, de 0 à 256. Voir plus bas |
| Mouvement | En tours par minute. 0 : fixe |

Le **néon** dessine le contour avec un milieu presque blanc et un halo des deux
côtés. Il lui faut un contour de quelques pixels.

Le **mouvement** dépend des couleurs. Une couleur par élément : la lumière baisse
et remonte une fois par tour. Deux couleurs : leur angle tourne. Toutes les
teintes : elles défilent.

## Marge autour de la source

Ce qui est dessiné hors de la source a besoin de place. Si une lueur ou une ombre
s'arrête trop tôt, augmentez ce réglage. Comptez au moins :

- l'épaisseur du contour s'il est extérieur, la moitié s'il est centré ;
- plus la taille de la lueur ;
- pour une ombre, l'épaisseur du contour, plus la distance, plus le flou.

Plus de marge, c'est plus de pixels à dessiner : gardez-la aussi petite que le
rendu le permet. Si vous rognez un côté de la source, la marge de ce côté ne se
voit pas.

## Préréglages

Néon violet, Ombre douce, Autocollant, Ombre nette, RVB, Bord de verre, Halo
bicolore, Pulsation lente. RVB et Pulsation lente bougent. Les autres sont fixes.
