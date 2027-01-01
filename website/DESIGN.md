---
version: alpha
name: Crown 96 website
description: Look of crownbot.app. The values are the ones in website/site.css.
colors:
  primary: "#f2cf7a"
  night: "#0a0e18"
  panel: "#0e172c"
  panel-top: "#13203d"
  field-dark: "#0d1322"
  selected: "#15264e"
  edge: "#8a6a3a"
  cream: "#f6e3b4"
  dim: "#c9b48c"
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

A night sky over a desert war: deep blue surfaces, gold lines, and the game's own sandy pictures as the
only bright areas. Yahya chose the navy on Jan 2 2027 in place of the first brown look, because blue is
opposite to sand and gold and makes the pictures stand out.

## Colors

- **Blue is only for surfaces.** Page `night`, cards `panel-top` fading to `panel`.
- **Gold is for headings, links, frames and the main button.** Never a gold background behind long text.
- **Cream** is the reading text, **dim** the second line. Both are above 8:1 on every surface.
- **Red** means a deal or a danger, as a background with white text. As text it is too weak (about 3:1).
- **Green** means open now or free (the daily gift, a running event). Nothing else is green.
- A shade over a picture is `rgba(8, 20, 52, a)`; the old near-black shades look muddy on the sandy pictures.
- Keep the brown out of new surfaces; brown stays only in gold edges and the gold button's gradient.

## Typography

Cinzel for English headings and buttons, Alegreya Sans for English text, Noto Kufi Arabic for everything
in Arabic. Arabic never gets letter spacing.

## Layout

Phones first (390 px), then 1280 px. Nothing may scroll sideways except card rows. Every text exists in
English and Arabic, and the page turns right-to-left in Arabic.

## Components

- One gold button per block, for the main action. Everything else is the plain dark button.
- Cards have a 2 px gold-brown edge; a brighter gold edge marks the live or chosen one.

## Do's and Don'ts

- Do use the variables of `:root` in site.css before writing a new colour.
- Do keep motion short, and still when the device asks for less motion.
- Don't edit the generated pages by hand: change tools/website_public.py and run it.
- Don't recolour the game's pictures; the page frames them.
