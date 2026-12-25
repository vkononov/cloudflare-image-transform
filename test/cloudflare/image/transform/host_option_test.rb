require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class HostOptionTest < Minitest::Test
        def test_urls_are_relative_even_when_a_host_is_configured
          transformer = Transformer.new(host: 'www.example.com')

          assert_equal '/cdn-cgi/image/format=auto,width=400/a.jpg', transformer.url('/a.jpg', width: 400)
          assert_equal '/cdn-cgi/image/format=auto,width=400/a.jpg 400w', transformer.srcset('/a.jpg', widths: [400])
        end

        def test_a_call_can_ask_for_an_absolute_url_on_the_configured_host
          transformer = Transformer.new(host: 'www.example.com')

          assert_equal 'https://www.example.com/cdn-cgi/image/format=auto,width=400/a.jpg',
                       transformer.url('/a.jpg', width: 400, absolute: true)
          assert_equal 'https://www.example.com/cdn-cgi/image/format=auto,width=100/a.jpg 100w, ' \
                       'https://www.example.com/cdn-cgi/image/format=auto,width=200/a.jpg 200w',
                       transformer.srcset('/a.jpg', widths: [100, 200], absolute: true)
        end

        def test_every_url_can_be_made_absolute_with_a_setting
          transformer = Transformer.new(host: 'www.example.com', absolute: true)

          assert_equal 'https://www.example.com/cdn-cgi/image/format=auto,width=1/a.jpg',
                       transformer.url('/a.jpg', width: 1)
          assert_equal 'https://www.example.com/cdn-cgi/image/format=auto,width=1/a.jpg 1w',
                       transformer.srcset('/a.jpg', widths: [1])
        end

        def test_a_call_can_ask_for_a_relative_url_when_the_setting_makes_them_absolute
          transformer = Transformer.new(host: 'www.example.com', absolute: true)

          assert_equal '/cdn-cgi/image/format=auto,width=1/a.jpg', transformer.url('/a.jpg', width: 1, absolute: false)
          assert_equal 'https://mail.example.com/cdn-cgi/image/format=auto,width=1/a.jpg',
                       transformer.url('/a.jpg', width: 1, host: 'mail.example.com')
        end

        def test_the_absolute_setting_needs_a_host_and_a_boolean
          assert_raises(InvalidOptionError) { Transformer.new(absolute: true).url('/a.jpg', width: 1) }
          assert_raises(ConfigurationError) { Transformer.new(absolute: 'yes') }
        end

        def test_settings_reject_values_that_would_silently_misconfigure
          assert_raises(ConfigurationError) { Transformer.new(enabled: 'false') }
          assert_raises(ConfigurationError) { Transformer.new(enabled: nil) }
          assert_raises(ConfigurationError) { Transformer.new(presets: nil) }
          assert_raises(ConfigurationError) { Transformer.new(image_options: nil) }
        end

        def test_presets_and_image_options_must_be_hashes
          struct = Struct.new(:width).new(100)
          [[], 'width=100', [[:width, 100]], struct].each do |value|
            assert_raises(ConfigurationError) { Transformer.new(presets: value) }
            assert_raises(ConfigurationError) { Transformer.new(image_options: value) }
          end
          [nil, 'width=100', [[:width, 100]], struct].each do |preset|
            assert_raises(ConfigurationError) { Transformer.new(presets: {hero: preset}) }
          end
        end

        def test_an_image_without_transformations_can_be_absolute_too
          transformer = Transformer.new(host: 'www.example.com', image_options: {format: nil})

          assert_equal '/a.jpg', transformer.url('/a.jpg')
          assert_equal 'https://www.example.com/a.jpg', transformer.url('/a.jpg', absolute: true)
        end

        def test_absolute_needs_a_configured_host
          error = assert_raises(InvalidOptionError) { Transformer.new.url('/a.jpg', width: 1, absolute: true) }

          assert_match(/Set host/, error.message)
          assert_raises(InvalidOptionError) { Transformer.new(host: 'www.example.com').url('/a.jpg', absolute: 'yes') }
        end

        def test_absolute_without_a_host_is_harmless_when_transformations_are_off
          transformer = Transformer.new(enabled: false)

          assert_equal '/a.jpg', transformer.url('/a.jpg', width: 1, absolute: true)
          assert_equal '', transformer.srcset('/a.jpg', widths: [100], absolute: true)
          assert_raises(InvalidOptionError) { transformer.url('/a.jpg', absolute: 'yes') }
        end

        def test_a_call_can_name_the_host_instead
          transformer = Transformer.new(host: 'www.example.com')

          assert_equal 'https://mail.example.com/cdn-cgi/image/format=auto,width=1/a.jpg',
                       transformer.url('/a.jpg', width: 1, host: 'mail.example.com')
          assert_equal 'https://mail.example.com/cdn-cgi/image/format=auto,width=1/a.jpg',
                       Transformer.new.url('/a.jpg', width: 1, host: 'mail.example.com')
        end

        def test_absolute_false_cannot_be_combined_with_a_host
          transformer = Transformer.new(host: 'www.example.com')

          assert_raises(InvalidOptionError) { transformer.url('/a.jpg', absolute: false, host: 'mail.example.com') }
          assert_equal '/cdn-cgi/image/format=auto,width=1/a.jpg', transformer.url('/a.jpg', width: 1, absolute: false)
        end

        def test_a_host_must_be_a_hostname
          ['https://www.example.com', 'www.example.com/path', 'www.example.com:8080', '', 5].each do |host|
            assert_raises(InvalidOptionError, "host: #{host.inspect}") { Transformer.new.url('/a.jpg', host: host) }
          end
        end

        def test_a_source_on_the_call_host_cannot_reach_the_reserved_path
          transformer = Transformer.new

          assert_raises(InvalidSourceError) do
            transformer.url('https://mail.example.com/cdn-cgi/trace', host: 'mail.example.com')
          end
        end
      end
    end
  end
end
