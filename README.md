# MySkinApp Starter

MySkinApp Starter is a Flutter-based skincare experience that combines product browsing, personalized AI guidance, journaling, and consultation-style workflows.

The app is designed to feel calm, approachable, and modern. Its current visual direction uses a softer muted theme rather than loud saturated colors, with gentle purples, blue-grays, teals, and light surface backgrounds.

## What the app includes

- **Home experience** with a welcome hero card, quick stats, and feature cards
- **Skin AI** flow for personalized skincare guidance
- **Product browsing** and product detail pages
- **Journal** features for saving routines and recommendations
- **Consultation**-style flows and review support
- **Firebase-backed data** for user content and app state

## Theme overview

The app theme follows a soft, skin-friendly design language:

- muted purple primary accents
- soft blue-gray secondary accents
- calm gradient cards for summary and feature sections
- light surfaces and readable contrast
- consistent rounded corners and gentle shadows

### Theme goals

- keep the interface soothing and easy to scan
- reduce visual noise
- make primary actions visible without feeling too bright
- keep card-based layouts friendly on both mobile and larger screens

## Main UI areas

### Home screen

The home screen brings together the app’s core entry points:

- welcome card
- quick activity stats
- feature grid for Skin AI, Products, Journal, and Consultation

### Skin AI screen

The Skin AI flow uses a structured prompt and JSON output format to provide:

- skin type or concern-based guidance
- routine suggestions
- safety notes
- follow-up questions when more context is needed

### Product detail screen

Product pages include product information, ratings, and review submission support.

### Journal and consultation flows

These areas support tracking user progress and saving AI-generated recommendations for later review.


## Running the app

Use your normal Flutter workflow for development:

- fetch packages
- run the app on a connected device or emulator
- use hot reload while testing UI and theme changes

If you need a reminder of the standard Flutter commands, see the official Flutter documentation:

- https://docs.flutter.dev/

## Configuration notes

This project may rely on local configuration files for environment-specific values.

Keep these safe and out of public sharing:

- API keys
- backend secrets
- private service credentials
- platform-specific config values

If the project uses local secret files, keep placeholder values in example files and store real values only in your local development environment.

## Design notes for contributors

When changing the UI theme:

- preserve layout and behavior unless a change is requested
- keep colors soft and readable
- prefer reusable color tokens over one-off hardcoded values
- test on both small and large screens when changing card layouts

## About this README

This README intentionally avoids sensitive configuration details and secret values. It is meant to describe the app’s theme, structure, and user-facing features only.
