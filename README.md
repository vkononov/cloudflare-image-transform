# Cloudflare Image Transform

[![Gem Version](https://img.shields.io/gem/v/cloudflare-image-transform.svg?label=Gem&logo=rubygems&logoColor=white)](https://rubygems.org/gems/cloudflare-image-transform)
[![Ruby](https://img.shields.io/badge/Ruby-2.6%20to%204.0-CC342D?logo=ruby&logoColor=white)](https://github.com/vkononov/cloudflare-image-transform/blob/main/.github/workflows/test.yml)
[![Test Matrix](https://img.shields.io/github/actions/workflow/status/vkononov/cloudflare-image-transform/test.yml?branch=main&label=Test%20Matrix&logo=github)](https://github.com/vkononov/cloudflare-image-transform/actions/workflows/test.yml)
[![Lint](https://img.shields.io/github/actions/workflow/status/vkononov/cloudflare-image-transform/lint.yml?branch=main&label=Lint&logo=github)](https://github.com/vkononov/cloudflare-image-transform/actions/workflows/lint.yml)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](https://opensource.org/license/MIT)

Build [Cloudflare Image Transformations](https://developers.cloudflare.com/images/optimization/transformations/url/) URLs in Ruby. Resize, crop, and convert images at Cloudflare's edge, with validated options and responsive `srcset` support.

Supports **Ruby 2.6 → latest**, with the full Ruby matrix tested daily in CI.

> [!TIP]
> **Using Rails?** [cloudflare-image-transform-rails](https://github.com/vkononov/cloudflare-image-transform-rails) adds a `cloudflare_image_tag` view helper to your Rails views. It is built on this gem and shares its configuration, so you can use both in the same app.

## Features

* **Zero configuration**: `url` and `srcset` work out of the box.
* **Validated**: Options and sources are checked, so a typo or untrusted input cannot produce a broken or unsafe URL.
* **Responsive images**: `srcset` builds one candidate per width and keeps the proportions of cropped images.
* **Safe by default**: Remote images are refused unless their host is trusted.
* **Lightweight**: No runtime dependencies and no network requests. Cloudflare does the image work.

## Table of Contents

- [Getting Started](#getting-started)
  - [Installation](#installation)
  - [Usage](#usage)
- [Absolute URLs](#absolute-urls)
- [Responsive Images](#responsive-images)
- [Configuration](#configuration)
  - [Presets](#presets)
- [Trusted Origins](#trusted-origins)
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

Options are passed as keywords. See the [Cloudflare reference](https://developers.cloudflare.com/images/optimization/features/) for details, and `OPTIONS` in [options.rb](lib/cloudflare/image/transform/options.rb) for the accepted values.

| Option | Purpose |
|--------|---------|
| `width`, `height` | Output size in pixels |
| `fit` | How the image fills that size, e.g. `:cover` crops to fill it |
| `format` | Output format. `:auto`, the default, picks the best one the browser supports |
| `gravity` | Which part to keep when cropping |
| `quality` | Compression, from 1 to 100 or a named level |
| `metadata` | Keep or remove EXIF and other metadata |
| `rotate`, `flip` | Rotate or mirror the image |
| `blur` | Blur radius |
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

For a different host, name it in the call with `host: 'cdn.example.com'`. Combining `host:` with `absolute: false` raises `InvalidOptionError`. Without `host` set, `absolute: true` raises `InvalidOptionError`. Neither option makes a host trusted for remote images, they only change how the URL is written. When `enabled` is `false`, the source is returned as it is, so URLs stay relative.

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
  config.host = 'www.example.com'
  config.enabled = true
  config.default_options = {format: :auto, quality: 80}
  config.presets = {card: {width: 640, height: 360, fit: :cover}}
end
```

| Setting | Default | Purpose |
|---------|---------|---------|
| `host` | none | Your site's host. Used for absolute URLs, and the only remote host trusted by default. See [Absolute URLs](#absolute-urls) |
| `absolute` | `false` | Makes every URL absolute, on `host`. See [Absolute URLs](#absolute-urls) |
| `enabled` | `true` | Turns transformations off. The `/cdn-cgi/image` path only exists on Cloudflare, so turn the gem off in development and test to keep images loading |
| `allowed_origins` | none | Remote hosts the gem builds URLs for. See [Trusted Origins](#trusted-origins) |
| `presets` | none | Named sets of options that you define and pick with `preset:`. See below |
| `default_options` | `{format: :auto}` | Options added to every call. Setting it replaces the default, so include `format: :auto` to keep the automatic format |

`default_options` is exactly what you set. For no options at all, set `config.default_options = {}`. Earlier versions had no default format.

When `enabled` is `false`, calls are still validated. `url` returns the encoded source and `srcset` returns `nil`.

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

An option in the call overrides the preset, which overrides `default_options`. Pass `nil` to remove an inherited option.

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

## Trusted Origins

A source is a root-relative path (`/uploads/photo.jpg`) or an HTTPS URL (`https://img.example.net/photo.jpg`). Credentials, ports, fragments, `..` segments, and paths starting with `//` are rejected.

Root-relative paths are always allowed. By default, a remote URL is accepted only when its host is the configured `host`, and with no `host` set every remote URL is refused. This stops a user-supplied URL from turning your Cloudflare zone into a free image proxy. Setting `allowed_origins` replaces that default. List every remote host you want to trust, including your own `host` if URLs on it should still work.

```ruby
config.host = 'www.example.com'
config.allowed_origins = ['www.example.com', 'img.example.net/uploads', '*.example.org']
```

| Entry | Allows |
|-------|--------|
| `img.example.net` | Only that host |
| `img.example.net/uploads` | That host, only inside `/uploads` (not `/uploads-private`) |
| `*.example.org` | `example.org` and all its subdomains |
| `*` | Every HTTPS host. It must be the only entry |

> [!WARNING]
> Only use `['*']` if you never pass user-supplied URLs. Otherwise anyone can make your zone transform and serve any image on the internet, and you pay for it.

> [!NOTE]
> The gem only checks the URLs it builds. Also restrict [Sources](https://developers.cloudflare.com/images/optimization/transformations/sources/) in Cloudflare, since anyone can type a transformation URL by hand. Cloudflare [checks only the initial URL](https://developers.cloudflare.com/images/optimization/transformations/sources/#follow-redirects) against that list and then follows redirects, even to hosts that are not allowed, so only allow hosts whose redirects you trust.

## Errors

All errors inherit from `Cloudflare::Image::Transform::Error`.

| Error | Raised when |
|-------|-------------|
| `InvalidOptionError` | An option or value is not supported, a preset does not exist, or `srcset` widths are not usable |
| `InvalidSourceError` | A source is not a root-relative path or an HTTPS URL |
| `OriginNotAllowedError` | A remote source is not trusted (a kind of `InvalidSourceError`) |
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
