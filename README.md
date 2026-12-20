# Cloudflare Image Transform

Build URLs for [Cloudflare Image Transformations](https://developers.cloudflare.com/images/optimization/transformations/url/) in Ruby.

When a browser requests a URL such as `/cdn-cgi/image/width=400,fit=cover/uploads/photo.jpg`, Cloudflare resizes, crops, and converts the image at its edge. This gem builds those URLs and checks every value, so a typo or untrusted input cannot produce a broken or unsafe URL.

It is for Ruby apps whose site is served through Cloudflare. The gem has no runtime dependencies, does not process images, and makes no network requests.

## Contents

- [How it works](#how-it-works)
- [Requirements](#requirements)
- [Installation](#installation)
- [Usage](#usage)
- [Responsive images](#responsive-images)
- [Configuration](#configuration)
- [Sources and trusted origins](#sources-and-trusted-origins)
- [Errors](#errors)
- [Development](#development)
- [License](#license)

## How it works

The gem only builds the URL. Cloudflare does the image work when the browser asks for it.

```mermaid
flowchart LR
  A[Your Ruby code] -->|puts the URL in the page| B[Browser]
  B -->|requests the URL| C[Cloudflare]
  C -->|fetches the source image| D[Your site or a trusted host]
  C -->|returns the transformed image| B
```

| Part | Responsibility |
| --- | --- |
| This gem | Validates options and sources, and builds the URL |
| Cloudflare | Fetches the source image, transforms it, caches the result, and serves it |

## Requirements

Enable transformations for the Cloudflare zone that serves your images. See [Transform via URL](https://developers.cloudflare.com/images/optimization/transformations/url/) for the steps. Without this, the URLs the gem builds return an error.

The supported Ruby versions are listed in the gemspec.

## Installation

Add the gem to your application's Gemfile.

```ruby
gem 'cloudflare-image-transform'
```

## Usage

The gem works without any configuration.

```ruby
Cloudflare::Image::Transform.url('/uploads/photo.jpg', width: 400, fit: :cover)
# => "/cdn-cgi/image/fit=cover,width=400/uploads/photo.jpg"
```

Use the result wherever you would use the original image path, for example in an `img` tag in a view.

Options are sorted in the URL, so the same call always gives the same URL, which keeps Cloudflare's cache effective. If a call ends up with no options at all, including defaults and presets, no transformation path is added.

### Options

Each option is passed as a keyword. See the [Cloudflare option reference](https://developers.cloudflare.com/images/optimization/features/) for what each one does. The exact values the gem accepts are listed in `OPTIONS` in [options.rb](lib/cloudflare/image/transform/options.rb).

| Option | Purpose |
| --- | --- |
| `width`, `height` | Size of the output image in pixels |
| `fit` | How the image fills that size, for example `:cover` crops to fill it |
| `format` | Output format. `:auto` lets Cloudflare choose the best one the browser supports |
| `gravity` | Which part of the image to keep when cropping |
| `quality` | Compression level, as a number from 1 to 100 or a named level |
| `metadata` | Whether to keep or remove EXIF and other metadata |
| `rotate`, `flip` | Rotate or mirror the image |
| `blur` | Blur radius |
| `anim` | Keep or drop the frames of an animated image |
| `onerror` | `:redirect` sends the browser to the original image when a transformation fails. Cloudflare only allows this for images on the same zone |

Any other option, and any value outside the allowed range, raises `InvalidOptionError`.

## Responsive images

`srcset` returns one candidate URL per width, sorted and without duplicates. The browser picks the smallest candidate that is sharp enough for the space the image takes up, so phones do not download desktop-sized images.

```ruby
Cloudflare::Image::Transform.srcset('/uploads/photo.jpg', widths: [320, 640, 960])
# => "/cdn-cgi/image/width=320/uploads/photo.jpg 320w, " \
#    "/cdn-cgi/image/width=640/uploads/photo.jpg 640w, " \
#    "/cdn-cgi/image/width=960/uploads/photo.jpg 960w"
```

Always pair `srcset` with the `sizes` attribute, which tells the browser how wide the image is on the page. Without it, the browser assumes the image fills the whole screen and picks a candidate that is larger than needed.

```erb
<img src="<%= Cloudflare::Image::Transform.url('/uploads/photo.jpg', width: 640) %>"
     srcset="<%= Cloudflare::Image::Transform.srcset('/uploads/photo.jpg', widths: [320, 640, 960]) %>"
     sizes="(min-width: 960px) 640px, 100vw">
```

### Sharp images on high-density screens

On a screen with twice the pixel density, an image shown at 48 pixels wide needs 96 pixels of image data to look sharp. The browser works this out itself, so list widths that cover the larger sizes. For an avatar shown at 48 pixels:

```ruby
Cloudflare::Image::Transform.srcset('/avatar.jpg', widths: [48, 96, 144])
```

```erb
<img srcset="<%= avatar_srcset %>" sizes="48px">
```

### Cropped images

When you pass both `width` and `height`, the height scales with each candidate width, so every candidate has the same proportions.

```ruby
Cloudflare::Image::Transform.srcset('/hero.jpg', widths: [320, 640], width: 640, height: 360, fit: :cover)
# => "/cdn-cgi/image/fit=cover,height=180,width=320/hero.jpg 320w, " \
#    "/cdn-cgi/image/fit=cover,height=360,width=640/hero.jpg 640w"
```

A `height` without a `width` raises `InvalidOptionError`, because there is no proportion to scale from.

## Configuration

Every setting is optional. Configure the gem once, for example in `config/initializers/cloudflare_image_transform.rb` in a Rails app.

```ruby
Cloudflare::Image::Transform.configure do |config|
  config.host = 'www.example.com'
  config.enabled = !Rails.env.development?
  config.presets = {card: {width: 640, height: 360, fit: :cover}}
  config.default_options = {format: :auto}
end
```

| Setting | Default | Purpose |
| --- | --- | --- |
| `host` | none | Makes root-relative sources return absolute URLs on this host. Use it for emails, feeds, and anything shown outside your site |
| `enabled` | `true` | Turns transformations off. Cloudflare creates the `/cdn-cgi/image` path at its edge, so it does not exist on a local server. Turn the gem off in development and test so images still load |
| `allowed_origins` | none | Which remote hosts the gem builds URLs for. See [Sources and trusted origins](#sources-and-trusted-origins) |
| `presets` | none | Named sets of options for images you use in several places |
| `default_options` | none | Options added to every call |

An option passed in a call overrides the preset, and the preset overrides the default options. Pass `nil` to remove an inherited option.

```ruby
Cloudflare::Image::Transform.url('/uploads/photo.jpg', preset: :card, format: nil)
```

When `enabled` is `false`, calls are still validated. `url` returns the encoded source without transformation options, and `srcset` returns `nil`, so an `srcset` attribute is left out of the HTML.

To use different settings in one place, create a separate transformer. Pass settings or a `Configuration` object, not both.

```ruby
shop = Cloudflare::Image::Transform::Transformer.new(host: 'shop.example.com')
shop.url('/products/chair.jpg', width: 400)
```

## Sources and trusted origins

A source is the image you want to transform. It must be one of:

- A root-relative path such as `/uploads/photo.jpg`, which is an image on your own site.
- An HTTPS URL such as `https://img.example.net/photo.jpg`, which is an image on another host.

The gem rejects anything that could be read as something else once it is placed inside a transformation URL. That includes `http` URLs, credentials, ports, fragments, `..` segments, and paths that start with `//`. These checks matter when the source comes from user input.

### Remote hosts

By default, the gem builds URLs only for your own site and for the `host` you configured. A remote source from any other host raises `OriginNotAllowedError`. This stops a user-supplied URL from turning your Cloudflare zone into a free image proxy.

To allow other hosts, list them in `allowed_origins`.

```ruby
Cloudflare::Image::Transform.configure do |config|
  config.allowed_origins = ['img.example.net/uploads', '*.example.org']
end
```

| Entry | Allows |
| --- | --- |
| `img.example.net` | Only that host |
| `img.example.net/uploads` | That host, and only paths inside `/uploads`. `/uploads-private` is not allowed |
| `*.example.org` | `example.org` and all its subdomains |
| `*` | Every HTTPS host. It must be the only entry in the list |

Only use `['*']` if you never pass user-supplied URLs. With it, anyone who can influence a URL can make your zone transform and serve any image on the internet, and you pay for it.

### Cloudflare enforces its own list

The gem only checks the URLs it builds. Anyone can still type a transformation URL by hand, and the gem cannot stop that. Cloudflare's [Sources](https://developers.cloudflare.com/images/optimization/transformations/sources/) setting restricts which hosts a zone accepts, so configure it to match `allowed_origins`.

Cloudflare checks only the first URL against that list. It then follows redirects, even to hosts that are not allowed, so only allow hosts whose redirects you trust.

## Errors

All errors inherit from `Cloudflare::Image::Transform::Error`.

| Error | Raised when |
| --- | --- |
| `InvalidOptionError` | An option or value is not supported, a preset does not exist, or `srcset` widths are not usable |
| `InvalidSourceError` | A source is not a root-relative path or an HTTPS URL, or it could be misread |
| `OriginNotAllowedError` | A remote source is not in the trusted origins. It is a kind of `InvalidSourceError` |
| `ConfigurationError` | A setting has an invalid value or does not exist |

## Development

Install dependencies, run the tests, and check Ruby and Markdown style.

```sh
bin/setup
bundle exec rake test
bin/lint --no-fix
```

Run `bin/lint` without the flag to fix style problems automatically.

| Check | CI job | What it protects |
| --- | --- | --- |
| `bin/lint --no-fix` | Lint | Consistent style in the Ruby code and in the Ruby examples in this README |
| `bundle exec rake test` | Test | The gem's behavior on every Ruby version it supports. It also runs nightly, so a new Ruby release that breaks the gem is noticed |

Both jobs must pass before a change is merged to `main`. Dependabot proposes updates to the GitHub Actions used by the workflows each week.

### Where things are

| File | Contents |
| --- | --- |
| [options.rb](lib/cloudflare/image/transform/options.rb) | The supported options and their allowed values |
| [source.rb](lib/cloudflare/image/transform/source.rb) | Checks and encoding for sources |
| [origin.rb](lib/cloudflare/image/transform/origin.rb) | Matching of trusted origins |
| [configuration.rb](lib/cloudflare/image/transform/configuration.rb) | The settings |
| [transformer.rb](lib/cloudflare/image/transform/transformer.rb) | `url` and `srcset` |

## License

The gem is available under the [MIT License](LICENSE.txt).
