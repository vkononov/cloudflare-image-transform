require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class TransformerTest < Minitest::Test
        def test_call_options_override_presets_which_override_defaults
          transformer = Transformer.new(
            image_options: {width: 900, format: :auto, quality: 80},
            presets: {card: {'width' => '640', 'quality' => nil, 'fit' => :cover}}
          )

          assert_equal '/cdn-cgi/image/fit=cover,width=320/uploads/photo.jpg',
                       transformer.url('/uploads/photo.jpg', preset: :card, format: nil, width: '320')
          assert_equal '/cdn-cgi/image/format=auto,quality=80,width=900/uploads/photo.jpg',
                       transformer.url('/uploads/photo.jpg')
          assert_raises(InvalidOptionError) { transformer.url('/uploads/photo.jpg', preset: :missing) }
        end

        def test_cdn_cgi_is_reserved_for_root_relative_sources_only
          transformer = Transformer.new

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
          transformer = Transformer.new

          assert_raises(InvalidSourceError) { transformer.url('https://other.example/CDN-CGI/image/width=1/a.jpg', width: 10) }
        end

        def test_without_any_options_the_source_is_returned_unchanged
          assert_equal '/uploads/photo.jpg', Transformer.new(image_options: {}).url('/uploads/photo.jpg')
          transformer = Transformer.new(host: 'www.example.com', image_options: {})

          assert_equal '/uploads/photo.jpg', transformer.url('/uploads/photo.jpg')
        end

        def test_disabled_mode_returns_the_encoded_source_without_transforming_it
          transformer = Transformer.new(enabled: false, host: 'www.example.com')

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

        def test_srcset_rejects_dpr_because_it_changes_the_output_width
          transformer = Transformer.new

          assert_raises(InvalidOptionError) { transformer.srcset('/a.jpg', dpr: 2, widths: [320]) }
        end

        def test_srcset_rejects_unusable_widths
          transformer = Transformer.new

          [[], nil, 320, [0], [nil], ['320,quality=1'], [Options::MAX_DIMENSION + 1]].each do |widths|
            assert_raises(InvalidOptionError, "expected #{widths.inspect} to be rejected") do
              transformer.srcset('/a.jpg', widths: widths)
            end
          end
        end

        def test_disabled_srcset_is_empty_but_still_validates
          transformer = Transformer.new(enabled: false)

          assert_equal '', transformer.srcset('/a.jpg', widths: [320])
          assert_raises(InvalidOptionError) { transformer.srcset('/a.jpg', widths: []) }
        end

        def test_settings_cannot_be_applied_to_a_shared_configuration
          shared = Configuration.new

          assert_raises(ConfigurationError) { Transformer.new(shared, host: 'www.example.com') }
        end

        def test_invalid_settings_are_rejected
          assert_raises(ConfigurationError) { Transformer.new(host: 'https://www.example.com') }
          assert_raises(ConfigurationError) { Transformer.new(host: 'www.example.com:8443') }
          assert_raises(ConfigurationError) { Transformer.new(unknown: true) }
          assert_raises(InvalidOptionError) { Transformer.new(presets: {card: {trim: 1}}) }
        end
      end

      class GroupOptionsTest < Minitest::Test
        def test_group_options_from_presets_reach_every_srcset_candidate_and_can_be_overridden
          transformer = Transformer.new(
            presets: {hero: {width: 640, quality: {level: 80, slow_connection: :low}, gravity: {x: 0.5, y: 0.3}}}
          )

          assert_equal '/cdn-cgi/image/format=auto,gravity=(x=0.5,y=0.3),quality=(level=80,slow-connection=low),' \
                       'width=320/a.jpg 320w, ' \
                       '/cdn-cgi/image/format=auto,gravity=(x=0.5,y=0.3),quality=(level=80,slow-connection=low),' \
                       'width=640/a.jpg 640w',
                       transformer.srcset('/a.jpg', preset: :hero, widths: [640, 320])
          assert_equal '/cdn-cgi/image/format=auto,gravity=(x=0.1,y=0.9),quality=60,width=640/a.jpg',
                       transformer.url('/a.jpg', preset: :hero, quality: 60, gravity: '0.1x0.9')
        end

        def test_srcset_names_the_scaled_height_when_it_is_too_large
          error = assert_raises(InvalidOptionError) do
            Transformer.new.srcset('/a.jpg', widths: [12_000], width: 1, height: 12_000)
          end
          assert_match(/height 144000000 for width 12000/, error.message)
        end

        def test_srcset_needs_pixel_widths
          transformer = Transformer.new

          assert_raises(InvalidOptionError) { transformer.srcset('/a.jpg', widths: [:auto]) }
          error = assert_raises(InvalidOptionError) do
            transformer.srcset('/a.jpg', width: :auto, height: 100, widths: [320])
          end
          assert_match(/needs a width in pixels/, error.message)
          assert_match(/width=320/, transformer.srcset('/a.jpg', width: :auto, widths: [320]))
        end
      end

      class RemoteSourcesTest < Minitest::Test
        def test_a_remote_https_source_is_passed_to_cloudflare
          transformer = Transformer.new(host: 'www.example.com')

          assert_equal '/cdn-cgi/image/format=auto,width=320/https://img.example.net/uploads/a%20b.jpg?variant=1',
                       transformer.url('https://IMG.example.net/uploads/a b.jpg?variant=1', width: 320)
          assert_equal '/cdn-cgi/image/format=auto,width=320/https://www.example.com/a.jpg',
                       transformer.url('https://www.example.com/a.jpg', width: 320)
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

          assert_equal '/cdn-cgi/image/fit=cover,format=auto,width=640/photo.jpg',
                       Transform.url('/photo.jpg', preset: :card)
          assert_equal '/cdn-cgi/image/fit=cover,format=auto,width=320/photo.jpg 320w',
                       Transform.srcset('/photo.jpg', preset: :card, widths: [320])
        end
      end
    end
  end
end
