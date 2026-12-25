# Cloudflare Image Transform

[![Gem Version](https://img.shields.io/gem/v/cloudflare-image-transform.svg?label=Gem&logo=rubygems&logoColor=white)](https://rubygems.org/gems/cloudflare-image-transform)
[![Ruby](https://img.shields.io/badge/Ruby-2.6%20to%204.0-CC342D?logo=ruby&logoColor=white)](https://github.com/vkononov/cloudflare-image-transform/blob/main/.github/workflows/test.yml)
[![Test Matrix](https://img.shields.io/github/actions/workflow/status/vkononov/cloudflare-image-transform/test.yml?branch=main&label=Test%20Matrix&logo=github)](https://github.com/vkononov/cloudflare-image-transform/actions/workflows/test.yml)
[![Lint](https://img.shields.io/github/actions/workflow/status/vkononov/cloudflare-image-transform/lint.yml?branch=main&label=Lint&logo=github)](https://github.com/vkononov/cloudflare-image-transform/actions/workflows/lint.yml)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](https://opensource.org/license/MIT)

Build [Cloudflare Image Transformations](https://developers.cloudflare.com/images/optimization/transformations/url/) URLs. Resize, crop, and convert images at Cloudflare's edge, with responsive `srcset` support and the best format by default.

Supports **Ruby 2.6 → latest**, with the full Ruby matrix tested daily in CI.

> [!TIP]
> **Using Rails?** [cloudflare-image-transform-rails](https://github.com/vkononov/cloudflare-image-transform-rails) adds a `cloudflare_image_tag` view helper to your Rails views. It is built on this gem and shares its configuration, so you can use both in the same app.

## Features

* **Zero configuration**: `url` and `srcset` work out of the box.
* **Best format by default**: Browsers get AVIF or WebP when they support it.
* **Responsive images**: `srcset` builds one candidate per width and keeps the proportions of cropped images.
* **Presets**: Name a set of options once and reuse it everywhere.
* **Lightweight**: No runtime dependencies and no network requests. Cloudflare does the image work.

## Table of Contents

- [Getting Started](#getting-started)
  - [Installation](#installation)
  - [Usage](#usage)
- [Absolute URLs](#absolute-urls)
- [Responsive Images](#responsive-images)
- [Configuration](#configuration)
  - [Presets](#presets)
- [Remote Sources](#remote-sources)
- [Errors](#errors)
- [Development](#development)
  - [Setup](#setup)
  - [Running the Test Suite](#running-the-test-suite)
  - [Code Linting](#code-linting)
- [Contributing](#contributing)
- [License](#license)

## Getting Started

### Installation

[Enable transformations](https://developers.cloudflare.com/images/optimization/transformations/url/) for the Cloudflare zone that serves your images, then add the gem to your Gemfile:

```ruby
gem 'cloudflare-image-transform'
```

```bash
bundle install
```

### Usage

```ruby
Cloudflare::Image::Transform.url('/uploads/photo.jpg', width: 400, fit: :cover)
# => "/cdn-cgi/image/fit=cover,format=auto,width=400/uploads/photo.jpg"
```

Use the result wherever you would use the image path:

```erb
<img src="<%= Cloudflare::Image::Transform.url('/uploads/photo.jpg', width: 400) %>">
```

Options are passed as keywords. See the [Cloudflare reference](https://developers.cloudflare.com/images/optimization/features/) for details, `OPTIONS` in [options.rb](lib/cloudflare/image/transform/options.rb) for the accepted words and numbers, and [group.rb](lib/cloudflare/image/transform/group.rb) for the settings that hash values accept. Anything else raises `InvalidOptionError`.

| Option | Purpose |
|--------|---------|
| `width`, `height` | Output size in pixels. `width: :auto` lets Cloudflare pick a width for the browser |
| `dpr` | Screen density multiplier, up to 2. It scales the output size, so `srcset` rejects it |
| `fit` | How the image fills that size, e.g. `:cover` crops to fill it |
| `format` | Output format. `:auto`, the default, picks the best one the browser supports |
| `gravity` | Which part to keep when cropping: `:auto`, `:face`, a side, or coordinates such as `{x: 0.5, y: 0.3}` (each from 0 to 1) |
| `zoom` | How closely to crop around a face, from 0 to 1. Use with `gravity: :face` |
| `quality` | Compression, from 1 to 100 or a named level. `{level: 80, slow_connection: 40}` sets a lower quality for slow connections |
| `metadata` | Keep or remove EXIF and other metadata |
| `rotate`, `flip` | Rotate or mirror the image |
| `blur` | Blur radius, from 0 to 250 |
| `sharpen` | Sharpening amount, from 0 to 10. `{mode: :gaussian, amount: 1, sigma: 1.5}` uses the Gaussian filter |
| `brightness`, `contrast`, `gamma`, `saturation` | Multipliers, where 1 leaves the image as it is |
| `border` | Adds a border: `{color: '#fff', width: 10}`, or `top`, `right`, `bottom` and `left` for single sides. Sizes are pixels or a percentage such as `'10p'` |
| `trim` | Removes pixels around the image: `:color` trims by border color, or give sides such as `{top: '10p', left: 20}`, or a kept area with `left`, `top`, `width` and `height` |
| `draw` | Overlays images, in order, such as `[{url: '/logo.png', bottom: 5, right: 5, width: '50p'}]`. Text overlays are not supported. The overlay URL cannot have a query string. It can point to any host, so it must come from your own code and never from user input |
| `background` | Fill color for padding and transparency: a CSS color name, a hex code such as `'#ff0000'`, or `rgb()`/`rgba()` with channels from 0 to 255. Names are not checked against the CSS list, so Cloudflare rejects an unknown one |
| `compression` | `:fast` favors speed over file size |
| `segment` | `:foreground` removes the background |
| `anim` | Keep or drop the frames of an animated image |
| `onerror` | `:redirect` sends the browser to the original image if the transformation fails (same Cloudflare zone only) |

## Absolute URLs

URLs are root-relative by default, such as `/cdn-cgi/image/width=400/uploads/photo.jpg`. Emails, feeds and anything else shown outside your site need absolute URLs. Pass `absolute: true` to `url` or `srcset` to get one for a single image. It uses the `host` setting:

```ruby
Cloudflare::Image::Transform.configure { |config| config.host = 'www.example.com' }

Cloudflare::Image::Transform.url('/uploads/photo.jpg', width: 400, absolute: true)
# => "https://www.example.com/cdn-cgi/image/format=auto,width=400/uploads/photo.jpg"
```

To make every URL absolute, set `config.absolute = true`. A call can still pass `absolute: false` to get a relative URL.

To use a different host for one call, such as for a feed served from another domain, pass `host:`. It does not need `config.host`:

```ruby
Cloudflare::Image::Transform.url('/uploads/photo.jpg', width: 400, host: 'cdn.example.com')
# => "https://cdn.example.com/cdn-cgi/image/format=auto,width=400/uploads/photo.jpg"
```

These raise `InvalidOptionError`: `host:` together with `absolute: false`, and `absolute: true` when no `host` is set. When `enabled` is `false`, the source is returned as it is, so URLs stay relative.

## Responsive Images

`srcset` returns one candidate per width, sorted and without duplicates:

```ruby
Cloudflare::Image::Transform.srcset('/uploads/photo.jpg', widths: [320, 640, 960, 1280])
# => "/cdn-cgi/image/format=auto,width=320/uploads/photo.jpg 320w, /cdn-cgi/image/format=auto,width=640/uploads/photo.jpg 640w, ..."
```

Always set `sizes` too. Without it, the browser assumes the image fills the screen and picks a candidate that is larger than needed.

```erb
<img src="<%= Cloudflare::Image::Transform.url('/uploads/photo.jpg', width: 640) %>"
     srcset="<%= Cloudflare::Image::Transform.srcset('/uploads/photo.jpg', widths: [320, 640, 960, 1280]) %>"
     sizes="(min-width: 960px) 640px, 100vw">
```

* **High-density screens**: Include widths for 2x and 3x screens. The `1280` above is for the 640 pixel slot on a 2x screen. For an avatar shown at 48 pixels, use `widths: [48, 96, 144]` with `sizes="48px"`.
* **Cropped images**: With both `width` and `height`, the height scales with each candidate, so every candidate has the same proportions: `srcset('/hero.jpg', widths: [320, 640], width: 640, height: 360, fit: :cover)`.

## Configuration

Configure the gem once, when your app boots. In a Rails app, use `config/initializers/cloudflare_image_transform.rb`:

```ruby
Cloudflare::Image::Transform.configure do |config|
  config.enabled = true
  config.host = 'www.example.com'
  config.image_options = {format: :auto, quality: 80}
  config.presets = {card: {width: 640, height: 360, fit: :cover}}
end
```

| Setting | Default | Purpose |
|---------|---------|---------|
| `enabled` | `true` | Turns transformations off. The `/cdn-cgi/image` path only exists on Cloudflare, so turn the gem off in development and test to keep images loading |
| `host` | none | Your site's host, used for absolute URLs. See [Absolute URLs](#absolute-urls) |
| `absolute` | `false` | Makes every URL absolute, on `host`. See [Absolute URLs](#absolute-urls) |
| `image_options` | `{format: :auto}` | Options added to every call. Setting it replaces the default, so include `format: :auto` to keep the automatic format |
| `presets` | none | Named sets of options that you define and pick with `preset:`. See below |

`image_options` is exactly what you set. For no options at all, set `config.image_options = {}`.

When `enabled` is `false`, calls are still validated. `url` returns the encoded source and `srcset` returns an empty string, so `srcset="..."` renders an empty attribute and the browser uses `src`. `enabled` and `absolute` accept only `true` or `false`, and `presets`, each preset and `image_options` must be Hashes; any other value raises `ConfigurationError`.

For different settings in one place, use a separate transformer. Pass settings or a `Configuration` object, not both:

```ruby
shop = Cloudflare::Image::Transform::Transformer.new(host: 'shop.example.com')
shop.url('/products/chair.jpg', width: 400)
```

### Presets

A preset is a name for a set of options that you use in several places. Define as many as you need, with names of your choice:

```ruby
config.presets = {
  card: {width: 640, height: 360, fit: :cover},
  avatar: {width: 48, height: 48, fit: :cover}
}
```

Pick one with `preset:`. The gem expands the name into the options, so Cloudflare only ever sees the final URL:

```ruby
Cloudflare::Image::Transform.url('/uploads/photo.jpg', preset: :card)
# => "/cdn-cgi/image/fit=cover,format=auto,height=360,width=640/uploads/photo.jpg"
```

An option in the call overrides the preset, which overrides `image_options`. Pass `nil` to remove an inherited option.

A preset can also hold the `widths` and `sizes` of a responsive image, so each slot is described in one place:

```ruby
config.presets = {
  article: {widths: [480, 720, 1080, 1440, 1728], sizes: '(min-width: 928px) 864px, calc(100vw - 32px)'}
}
```

`srcset` uses the preset's `widths` when the call gives none, and a `widths:` in the call replaces them. The gem does not read `sizes`. Get it back with `preset`, to fill in the `sizes` attribute:

```ruby
Cloudflare::Image::Transform.srcset('/uploads/photo.jpg', preset: :article)
Cloudflare::Image::Transform.preset(:article)[:sizes]
# => "(min-width: 928px) 864px, calc(100vw - 32px)"
```

Write `sizes` in `px`, `vw` and `calc`. A `rem` in `sizes` does not follow a font size that your CSS sets on `html`, so it can disagree with your layout.

## Remote Sources

A source is a root-relative path (`/uploads/photo.jpg`) or an HTTPS URL (`https://img.example.net/photo.jpg`). The gem raises `InvalidSourceError` for:

* Credentials, ports and fragments in a URL.
* Dot segments (`.` and `..`, also when encoded), a path that starts with `//`, backslashes, control characters, and double-encoded characters such as `%252e`.
* A path under `/cdn-cgi/`, so a source cannot nest another transformation.
* A `nil` or blank source. A record without an image raises instead of returning `nil`, so check for the image before calling `url` or `srcset`, or the page returns a 500.

The gem does not decide which remote hosts can be transformed. Cloudflare does, through [Sources](https://developers.cloudflare.com/images/optimization/transformations/sources/) in the dashboard. By default it accepts images from any hostname in your zone, including subdomains, and refuses everything else. Add an origin there to transform images from another host. The gem accepts any HTTPS host in a source, including IP addresses, so the allowlist is the only control over which hosts Cloudflare fetches. Keep it limited to origins you trust, especially when a source can come from user input.

## Errors

All errors inherit from `Cloudflare::Image::Transform::Error`.

| Error | Raised when |
|-------|-------------|
| `InvalidOptionError` | An option or value is not supported, a preset does not exist, or `srcset` widths are not usable |
| `InvalidSourceError` | A source is not a root-relative path or an HTTPS URL, or is not safe to use in a transformation URL |
| `ConfigurationError` | A setting does not exist or has an invalid value |

## Development

### Setup

```bash
bin/setup
```

### Running the Test Suite

```bash
bundle exec rake test
```

> **CI Note:** The GitHub Action [.github/workflows/test.yml](.github/workflows/test.yml) runs this command across the supported Ruby matrix daily.

### Code Linting

Run RuboCop, including the Ruby examples in this README:

```bash
bin/lint
```

> **CI Note:** We run `bin/lint --no-fix` via [.github/workflows/lint.yml](.github/workflows/lint.yml) on the latest Ruby only.

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/vkononov/cloudflare-image-transform.

## License

The gem is available as open source under the terms of the [MIT License](LICENSE.txt).
