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
        end

        def test_without_any_options_the_source_is_returned_unchanged
          assert_equal '/uploads/photo.jpg', Transformer.new.url('/uploads/photo.jpg')
          assert_equal 'https://www.example.com/uploads/photo.jpg',
                       Transformer.new(host: 'www.example.com').url('/uploads/photo.jpg')
        end

        def test_remote_source_must_match_both_the_origin_and_path
          transformer = Transformer.new(allowed_origins: ['*.example.net/uploads/'])

          assert_equal '/cdn-cgi/image/width=320/https://img.example.net/uploads/a%20b.jpg?variant=1',
                       transformer.url('https://img.example.net/uploads/a b.jpg?variant=1', width: 320)

          assert_raises(OriginNotAllowedError) do
            transformer.url('https://img.example.net/private/a.jpg', width: 320)
          end
          assert_raises(OriginNotAllowedError) do
            transformer.url('https://img.example.net.example.org/uploads/a.jpg', width: 320)
          end
        end

        def test_without_an_origin_list_only_the_own_hosts_are_trusted
          transformer = Transformer.new(host: 'www.example.com', source_host: 'app.example.org')

          assert_equal 'https://www.example.com/cdn-cgi/image/width=320/https://app.example.org/a.jpg',
                       transformer.url('/a.jpg', width: 320)
          assert_equal 'https://www.example.com/cdn-cgi/image/width=320/https://app.example.org/a.jpg',
                       transformer.url('https://app.example.org/a.jpg', width: 320)
          assert_raises(OriginNotAllowedError) { transformer.url('https://img.example.net/a.jpg', width: 320) }
        end

        def test_a_wildcard_trusts_every_host_but_only_when_it_stands_alone
          assert_equal '/cdn-cgi/image/width=320/https://img.example.net/a.jpg',
                       Transformer.new(allowed_origins: ['*']).url('https://img.example.net/a.jpg', width: 320)
          assert_raises(ConfigurationError) { Transformer.new(allowed_origins: ['*', 'img.example.net']) }
        end

        def test_disabled_mode_validates_the_call_and_returns_the_source
          transformer = Transformer.new(enabled: false)

          assert_equal '/photo.jpg', transformer.url('/photo.jpg', width: 320)
          ['//example.net/photo.jpg', '/uploads/%2e%2e/private.jpg', 'https://user@example.net/photo.jpg'].each do |s|
            assert_raises(InvalidSourceError) { transformer.url(s, width: 320) }
          end
          assert_raises(OriginNotAllowedError) { transformer.url('https://img.example.net/a.jpg', width: 320) }
          assert_raises(InvalidOptionError) { transformer.url('/photo.jpg', width: '320,quality=1') }
        end

        def test_strict_presets_require_a_known_preset_and_no_overrides
          transformer = Transformer.new(strict_presets: true, presets: {card: {width: 320, fit: :cover}})

          assert_equal '/cdn-cgi/image/fit=cover,width=320/photo.jpg', transformer.url('/photo.jpg', preset: :card)
          assert_raises(InvalidOptionError) { transformer.url('/photo.jpg', width: 320) }
          assert_raises(InvalidOptionError) { transformer.url('/photo.jpg', preset: :card, width: 100) }
          assert_raises(InvalidOptionError) { transformer.url('/photo.jpg', preset: :missing) }
        end

        def test_invalid_settings_are_rejected
          assert_raises(ConfigurationError) { Transformer.new(host: 'https://www.example.com') }
          assert_raises(ConfigurationError) { Transformer.new(host: 'www.example.com:8443') }
          assert_raises(ConfigurationError) { Transformer.new(path_prefix: '/cdn-cgi/image/') }
          assert_raises(ConfigurationError) { Transformer.new(path_prefix: 'cdn-cgi') }
          assert_raises(ConfigurationError) { Transformer.new(allowed_origins: 'img.example.net') }
          assert_raises(ConfigurationError) { Transformer.new(allowed_origins: ['https://img.example.net']) }
          assert_raises(ConfigurationError) { Transformer.new(unknown: true) }
          assert_raises(InvalidOptionError) { Transformer.new(presets: {card: {sharpen: 1}}) }
        end

        def test_a_custom_path_prefix_is_used_in_the_url
          assert_equal '/img/width=320/photo.jpg', Transformer.new(path_prefix: '/img').url('/photo.jpg', width: 320)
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

          assert_equal 'https://www.example.com/cdn-cgi/image/fit=cover,width=640/photo.jpg',
                       Transform.url('/photo.jpg', preset: :card)
        end
      end
    end
  end
end
