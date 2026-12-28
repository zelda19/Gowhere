---
title: Product Vision
description: Unified Eat & Trip board for indecisive solo outings and no-login group hangouts
---

# Product Vision

## Problem
Deciding where to eat or where to go—whether alone ("I'm indecisive and want to go out") or with a group ("where is the barkada going Friday?")—usually turns into endless scrolling across TikTok, Google Maps saves, and group chats.

## Core Idea
One workspace where you save places (restaurants, cafes, hangout spots, trip destinations), filter them by what matters *right now*, and either **spin/pick for yourself** or **vote together live**—with zero personal login required.

## Modes (Day 1)
Both modes live inside one shared workspace and share the same card, filter, visit-history, and decision engine:
- **Eat mode** — restaurants, cafes, street food, bars (tagged by cuisine & vibe)
- **Trip / Hangout mode** — beaches, roadtrips, parks, malls, activities, staycations (tagged by activity & stay type)
- **Solo vs. Group flow** — works equally well for a single indecisive user ("Just Me" quick filter + **Decide for Me** randomizer) and a group outing (RSVP + live voting + tie-breaker spin).

## Required Features (MVP)
1. **No-login convenience** — open a shareable link/code, type your name (or tap your existing member chip), and start adding, filtering, or voting immediately.
2. **Who is coming (RSVP)** — per-outing `Going`, `Maybe`, `Out` status; smart filters can target everyone marked `Going`.
3. **Budget filter** — 4 price tiers (`₱` to `₱₱₱₱`) plus optional estimated cost per person.
4. **Cuisine / Category filter** — multi-select include & exclude tags (cuisine for Eat, activity/vibe for Trip).
5. **Distance filter** — straight-line distance (km) from a chosen meetup/starting pin (`< 3 km`, `< 10 km`, `< 30 km`, etc.).
6. **Haven't visited yet** — per-member visit log with one-tap "Mark Visited", powering **"New to me"** and **"New to everyone coming"** filters.
7. **Save, vote & decide** — live group upvotes/shortlisting, plus a **"Spin / Decide for Me"** picker for indecisive solo outings or tied group votes.

## Non-Goals (Not in MVP)
- Email/password or OAuth personal accounts (keep friction at zero).
- Turn-by-turn navigation or paid Google Maps billing APIs.
- Expense splitting / payment processing or booking integrations.
- Public social feed or user discovery across groups.
