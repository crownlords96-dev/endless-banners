---
version: alpha
name: Crown 96 website
description: Look of crownbot.app. The values are the ones in website/site.css.
colors:
  primary: "#f2cf7a"
  night: "#20111c"
  panel: "#5a1f24"
  panel-top: "#4a1f4f"
  field-dark: "#2e1627"
  selected: "#672854"
  edge: "#c98a4a"
  cream: "#f6e3b4"
  dim: "#dfcaa6"
  red: "#c8372d"
  green: "#58b368"
typography:
  h1:
    fontFamily: Cinzel
    fontSize: 30px
    fontWeight: 700
    lineHeight: 1.2
  h2:
    fontFamily: Cinzel
    fontSize: 20px
    fontWeight: 700
    lineHeight: 1.3
  body:
    fontFamily: Alegreya Sans
    fontSize: 17px
    lineHeight: 1.6
  arabic:
    fontFamily: Noto Kufi Arabic
    fontSize: 17px
    lineHeight: 1.6
    letterSpacing: 0px
rounded:
  md: 12px
  lg: 18px
components:
  card:
    backgroundColor: "{colors.panel}"
    textColor: "{colors.cream}"
    rounded: "{rounded.lg}"
  button-plain:
    backgroundColor: "{colors.field-dark}"
    textColor: "{colors.cream}"
    rounded: "{rounded.md}"
  tab-selected:
    backgroundColor: "{colors.selected}"
    textColor: "#ffffff"
---

## Overview

A battle at sunset: plum at the top, wine red below, an orange glow in the corner. The colours come from the
sky in the game's own pictures, so the page and the art look like one piece. Yahya chose this blend on
Jan 2 2027, after the first brown look and a flat navy that he did not like.

## Colors

- **Surfaces blend two colours, never one flat colour.** The page is the fixed layer `body::before`; cards go
  from `panel-top` (plum) to `panel` (wine) at 145 degrees.
- **The main button** is `--act`, orange to red, with white text and a gold edge.
- **Gold** is for headings, links and frames. **Cream** is the reading text, **dim** the second line.
- **Red** alone means a deal or a danger, and it is brighter than the wine of the cards.
- **Green** means open now or free (the daily gift, a running event). Nothing else is green.
- A shade over a picture is plum, `rgba(44, 14, 44, a)`; near-black shades look muddy on the sandy pictures.

## Typography

Cinzel for English headings and buttons, Alegreya Sans for English text, Noto Kufi Arabic for everything
in Arabic. Arabic never gets letter spacing.

## Layout

Phones first (390 px), then 1280 px. Nothing may scroll sideways except card rows. Every text exists in
English and Arabic, and the page turns right-to-left in Arabic.

## Components

- One orange button per block, for the main action. Everything else is the plain dark button.
- Cards have a 2 px copper edge; a brighter gold edge marks the live or chosen one.

## Do's and Don'ts

- Do use the variables of `:root` in site.css before writing a new colour.
- Do keep motion short, and still when the device asks for less motion.
- Don't edit the generated pages by hand: change tools/website_public.py and run it.
- Don't recolour the game's pictures; the page frames them.

## Weight

Many players are on weak networks. After adding or changing a picture run `python3 -I tools/website_light.py`
(it makes the .webp the pages show), then `python3 -I tools/website_public.py`. On a phone the hero's film
comes only when the network proves quick. The home page should stay under 600 KB on a slow phone.
