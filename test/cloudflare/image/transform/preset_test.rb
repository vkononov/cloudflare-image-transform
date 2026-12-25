require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class PresetTest < Minitest::Test
        def teardown
          Transform.configuration = nil
        end

        def test_a_hash_is_not_mistaken_for_a_configuration
          assert_raises(ConfigurationError) { Transformer.new({host: 'www.example.com'}) }
          assert_raises(ConfigurationError) { Transformer.new(false) }
          assert_raises(ConfigurationError) { Transform.configuration = {host: 'www.example.com'} }
        end

        def test_presets_whose_names_collide_are_rejected
          assert_raises(ConfigurationError) { Transformer.new(presets: {'card' => {width: 1}, card: {width: 2}}) }
        end

        def test_widths_and_sizes_stay_out_of_the_url_and_feed_srcset
          transformer = Transformer.new(
            presets: {card: {'widths' => [640, '320', 640], sizes: '(min-width: 768px) 50vw, 100vw', fit: :cover}}
          )

          assert_equal '/cdn-cgi/image/fit=cover,format=auto/photo.jpg', transformer.url('/photo.jpg', preset: :card)
          assert_equal '/cdn-cgi/image/fit=cover,format=auto,width=320/photo.jpg 320w, ' \
                       '/cdn-cgi/image/fit=cover,format=auto,width=640/photo.jpg 640w',
                       transformer.srcset('/photo.jpg', preset: :card)
          assert_equal '/cdn-cgi/image/fit=cover,format=auto,width=100/photo.jpg 100w',
                       transformer.srcset('/photo.jpg', preset: :card, widths: [100])
          assert_equal({fit: 'cover', widths: [320, 640], sizes: '(min-width: 768px) 50vw, 100vw'},
                       transformer.preset(:card))
          assert_raises(InvalidOptionError) { transformer.preset(:missing) }
        end

        def test_srcset_needs_widths_from_the_call_or_the_preset
          transformer = Transformer.new(presets: {plain: {fit: :cover}})

          assert_raises(InvalidOptionError) { transformer.srcset('/photo.jpg', preset: :plain) }
          assert_raises(InvalidOptionError) { transformer.srcset('/photo.jpg') }
        end

        def test_invalid_widths_and_sizes_are_rejected
          [[], 320, [0], [nil], [Options::MAX_DIMENSION + 1]].each do |widths|
            assert_raises(InvalidOptionError) { Transformer.new(presets: {card: {widths: widths}}) }
          end
          ['', '  ', 100, ['100vw']].each do |sizes|
            assert_raises(InvalidOptionError) { Transformer.new(presets: {card: {sizes: sizes}}) }
          end
        end

        def test_the_shared_configuration_exposes_presets
          Transform.configure { |config| config.presets = {card: {width: 640, widths: [320], sizes: '100vw'}} }

          assert_equal({width: 640, widths: [320], sizes: '100vw'}, Transform.preset(:card))
          assert_equal '/cdn-cgi/image/format=auto,width=320/a.jpg 320w', Transform.srcset('/a.jpg', preset: :card)
        end
      end
    end
  end
end
