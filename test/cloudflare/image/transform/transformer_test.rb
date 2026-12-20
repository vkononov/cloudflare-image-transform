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

        def test_without_an_origin_list_only_the_own_host_is_trusted
          transformer = Transformer.new(host: 'www.example.com')

          assert_equal 'https://www.example.com/cdn-cgi/image/width=320/https://www.example.com/a.jpg',
                       transformer.url('https://www.example.com/a.jpg', width: 320)
          assert_raises(OriginNotAllowedError) { transformer.url('https://img.example.net/a.jpg', width: 320) }
        end

        def test_a_wildcard_trusts_every_host_but_only_when_it_stands_alone
          assert_equal '/cdn-cgi/image/width=320/https://img.example.net/a.jpg',
                       Transformer.new(allowed_origins: ['*']).url('https://img.example.net/a.jpg', width: 320)
          assert_raises(ConfigurationError) { Transformer.new(allowed_origins: ['*', 'img.example.net']) }
        end

        def test_disabled_mode_returns_the_encoded_source_without_transforming_it
          transformer = Transformer.new(enabled: false, host: 'www.example.com', allowed_origins: ['*'])

          assert_equal '/photo.jpg', transformer.url('/photo.jpg', width: 320)
          assert_equal '/a.jpg?%22%3E%3Cimg%20src=x%20onerror=alert(1)%3E',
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
