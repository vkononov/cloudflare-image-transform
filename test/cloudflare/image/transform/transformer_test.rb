require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class TransformerTest < Minitest::Test
        def test_call_options_override_presets_which_override_defaults
          transformer = Transformer.new(
            default_options: {width: 900, format: :auto, quality: 80},
            presets: {card: {'width' => '640', 'quality' => nil, 'fit' => :cover}}
          )

          assert_equal '/cdn-cgi/image/fit=cover,width=320/uploads/photo.jpg',
                       transformer.url('/uploads/photo.jpg', preset: :card, format: nil, width: '320')
          assert_equal '/cdn-cgi/image/format=auto,quality=80,width=900/uploads/photo.jpg',
                       transformer.url('/uploads/photo.jpg')
          assert_raises(InvalidOptionError) { transformer.url('/uploads/photo.jpg', preset: :missing) }
        end

        def test_cdn_cgi_is_reserved_for_root_relative_sources_only
          transformer = Transformer.new(allowed_origins: ['img.example.net/cdn-cgi/imgproxy'])

          ['/cdn-cgi/image/width=1/https://other.example/a.jpg', '/CDN-CGI/image/width=1/a.jpg',
           '/cdn-cgi;x/image/width=1/https://other.example/a.jpg'].each do |source|
            assert_raises(InvalidSourceError) { transformer.url(source, width: 10) }
          end
          assert_equal '/cdn-cgi/image/format=auto,width=10/https://img.example.net/cdn-cgi/imgproxy/a.jpg',
                       transformer.url('https://img.example.net/cdn-cgi/imgproxy/a.jpg', width: 10)
          assert_equal '/cdn-cgi/image/format=auto,width=10/uploads/cdn-cgi/a.jpg',
                       transformer.url('/uploads/cdn-cgi/a.jpg', width: 10)
        end

        def test_cdn_cgi_is_reserved_on_the_transform_host
          transformer = Transformer.new(host: 'www.example.com')

          assert_raises(InvalidSourceError) do
            transformer.url('https://www.example.com/cdn-cgi/image/width=1/https://other.example/a.jpg', width: 10)
          end
        end

        def test_a_transform_url_on_any_host_cannot_be_nested
          transformer = Transformer.new(allowed_origins: ['*'])

          assert_raises(InvalidSourceError) { transformer.url('https://other.example/CDN-CGI/image/width=1/a.jpg', width: 10) }
        end

        def test_without_any_options_the_source_is_returned_unchanged
          assert_equal '/uploads/photo.jpg', Transformer.new(default_options: {format: nil}).url('/uploads/photo.jpg')
          transformer = Transformer.new(host: 'www.example.com', default_options: {format: nil})

          assert_equal 'https://www.example.com/uploads/photo.jpg', transformer.url('/uploads/photo.jpg')
        end

        def test_disabled_mode_returns_the_encoded_source_without_transforming_it
          transformer = Transformer.new(enabled: false, host: 'www.example.com', allowed_origins: ['*'])

          assert_equal '/photo.jpg', transformer.url('/photo.jpg', width: 320)
          assert_equal '/a.jpg?%22%3E%3Cimg%20src=x%20onerror=alert%281%29%3E',
                       transformer.url('/a.jpg?"><img src=x onerror=alert(1)>', width: 320)
          assert_equal 'https://img.example.net/a%20b.jpg', transformer.url('https://IMG.example.net/a b.jpg')
        end

        def test_disabled_mode_still_validates_the_call
          transformer = Transformer.new(enabled: false)

          ['//example.net/photo.jpg', '/uploads/%2e%2e/private.jpg', 'https://user@example.net/photo.jpg'].each do |s|
            assert_raises(InvalidSourceError) { transformer.url(s, width: 320) }
          end
          assert_raises(OriginNotAllowedError) { transformer.url('https://img.example.net/a.jpg', width: 320) }
          assert_raises(InvalidOptionError) { transformer.url('/photo.jpg', width: '320,quality=1') }
        end

        def test_srcset_has_one_sorted_candidate_per_distinct_width
          transformer = Transformer.new(presets: {hero: {fit: :cover, format: :auto}})

          assert_equal '/cdn-cgi/image/fit=cover,format=auto,width=320/photo.jpg 320w, ' \
                       '/cdn-cgi/image/fit=cover,format=auto,width=960/photo.jpg 960w',
                       transformer.srcset('/photo.jpg', preset: :hero, widths: [960, '320', 960])
        end

        def test_srcset_scales_the_height_to_keep_the_aspect_ratio
          transformer = Transformer.new

          assert_equal '/cdn-cgi/image/fit=cover,format=auto,height=180,width=320/a.jpg 320w, ' \
                       '/cdn-cgi/image/fit=cover,format=auto,height=360,width=640/a.jpg 640w',
                       transformer.srcset('/a.jpg', width: 640, height: 360, fit: :cover, widths: [640, 320])
          assert_raises(InvalidOptionError) { transformer.srcset('/a.jpg', height: 360, widths: [320]) }
          assert_raises(InvalidOptionError) do
            transformer.srcset('/a.jpg', width: 100, height: 100, widths: [Options::MAX_DIMENSION + 1])
          end
          assert_raises(InvalidOptionError) do
            transformer.srcset('/a.jpg', width: 100, height: 200, widths: [Options::MAX_DIMENSION])
          end
        end

        def test_srcset_rejects_unusable_widths_and_untrusted_sources
          transformer = Transformer.new

          [[], nil, 320, [0], [nil], ['320,quality=1'], [Options::MAX_DIMENSION + 1]].each do |widths|
            assert_raises(InvalidOptionError, "expected #{widths.inspect} to be rejected") do
              transformer.srcset('/a.jpg', widths: widths)
            end
          end
          assert_raises(OriginNotAllowedError) { transformer.srcset('https://img.example.net/a.jpg', widths: [320]) }
        end

        def test_disabled_srcset_is_nil_but_still_validates
          transformer = Transformer.new(enabled: false)

          assert_nil transformer.srcset('/a.jpg', widths: [320])
          assert_raises(InvalidOptionError) { transformer.srcset('/a.jpg', widths: []) }
        end

        def test_settings_cannot_be_applied_to_a_shared_configuration
          shared = Configuration.new

          assert_raises(ConfigurationError) { Transformer.new(shared, allowed_origins: ['*']) }
          assert_raises(OriginNotAllowedError) { Transformer.new(shared).url('https://img.example.net/a.jpg') }
        end

        def test_invalid_settings_are_rejected
          assert_raises(ConfigurationError) { Transformer.new(host: 'https://www.example.com') }
          assert_raises(ConfigurationError) { Transformer.new(host: 'www.example.com:8443') }
          assert_raises(ConfigurationError) { Transformer.new(allowed_origins: 'img.example.net') }
          assert_raises(ConfigurationError) { Transformer.new(allowed_origins: ['https://img.example.net']) }
          assert_raises(ConfigurationError) { Transformer.new(unknown: true) }
          assert_raises(InvalidOptionError) { Transformer.new(presets: {card: {sharpen: 1}}) }
        end
      end

      class TrustedOriginsTest < Minitest::Test
        def test_remote_source_must_match_both_the_origin_and_path
          transformer = Transformer.new(allowed_origins: ['*.example.net/uploads/'])

          assert_equal '/cdn-cgi/image/format=auto,width=320/https://img.example.net/uploads/a%20b.jpg?variant=1',
                       transformer.url('https://img.example.net/uploads/a b.jpg?variant=1', width: 320)

          assert_raises(OriginNotAllowedError) do
            transformer.url('https://img.example.net/private/a.jpg', width: 320)
          end
          assert_raises(OriginNotAllowedError) do
            transformer.url('https://img.example.net.example.org/uploads/a.jpg', width: 320)
          end
        end

        def test_without_an_origin_list_only_the_own_host_is_trusted
          transformer = Transformer.new(host: 'www.example.com')

          assert_equal 'https://www.example.com/cdn-cgi/image/format=auto,width=320/https://www.example.com/a.jpg',
                       transformer.url('https://www.example.com/a.jpg', width: 320)
          assert_raises(OriginNotAllowedError) { transformer.url('https://img.example.net/a.jpg', width: 320) }
          assert_raises(OriginNotAllowedError) { Transformer.new.url('https://www.example.com/a.jpg', width: 320) }
        end

        def test_an_origin_list_replaces_the_default_trust_in_the_own_host
          listed = Transformer.new(host: 'www.example.com', allowed_origins: ['img.example.net'])

          assert_raises(OriginNotAllowedError) { listed.url('https://www.example.com/a.jpg', width: 320) }
          assert_equal 'https://www.example.com/cdn-cgi/image/format=auto,width=320/a.jpg',
                       listed.url('/a.jpg', width: 320)

          both = Transformer.new(host: 'www.example.com', allowed_origins: ['www.example.com', 'img.example.net'])

          assert_equal 'https://www.example.com/cdn-cgi/image/format=auto,width=320/https://www.example.com/a.jpg',
                       both.url('https://www.example.com/a.jpg', width: 320)
        end

        def test_a_wildcard_trusts_every_host_but_only_when_it_stands_alone
          assert_equal '/cdn-cgi/image/format=auto,width=320/https://img.example.net/a.jpg',
                       Transformer.new(allowed_origins: ['*']).url('https://img.example.net/a.jpg', width: 320)
          assert_raises(ConfigurationError) { Transformer.new(allowed_origins: ['*', 'img.example.net']) }
        end
      end

      class ModuleApiTest < Minitest::Test
        def teardown
          Transform.configuration = nil
        end

        def test_configure_sets_the_shared_configuration_used_by_url
          Transform.configure do |config|
            config.host = 'www.example.com'
            config.presets = {card: {width: 640, fit: :cover}}
          end

          assert_equal 'https://www.example.com/cdn-cgi/image/fit=cover,format=auto,width=640/photo.jpg',
                       Transform.url('/photo.jpg', preset: :card)
          assert_equal 'https://www.example.com/cdn-cgi/image/fit=cover,format=auto,width=320/photo.jpg 320w',
                       Transform.srcset('/photo.jpg', preset: :card, widths: [320])
        end
      end
    end
  end
end
