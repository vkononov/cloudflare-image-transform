require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class OptionsTest < Minitest::Test
        def test_equivalent_spellings_produce_the_same_canonical_string
          options = Options.normalize('width' => '320', :gravity => :auto, 'fit' => nil, :quality => 'medium_high')

          assert_equal 'gravity=auto,quality=medium-high,width=320', Options.serialize(options.compact)
        end

        def test_quality_accepts_a_percentage_or_a_named_level
          assert_equal({quality: 85}, Options.normalize(quality: '85'))
          assert_equal({quality: 'low'}, Options.normalize(quality: :low))
        end

        def test_unknown_options_and_out_of_range_values_are_rejected
          assert_raises(InvalidOptionError) { Options.normalize(trim: 1) }
          assert_raises(InvalidOptionError) { Options.normalize(width: 0) }
          assert_raises(InvalidOptionError) { Options.normalize(blur: 251) }
          assert_raises(InvalidOptionError) { Options.normalize(width: Options::MAX_DIMENSION + 1) }
          assert_raises(InvalidOptionError) { Options.normalize(quality: 101) }
          assert_raises(InvalidOptionError) { Options.normalize(rotate: 45) }
        end

        def test_simple_cloudflare_options_are_accepted
          url = Options.serialize(Options.normalize(
                                    width: :auto, blur: 0, dpr: '1.5', brightness: 12, sharpen: 3,
                                    compression: :fast, segment: :foreground, zoom: 0.5, trim: :color
                                  ))

          assert_equal 'blur=0,brightness=12,compression=fast,dpr=1.5,segment=foreground,' \
                       'sharpen=3,trim=color,width=auto,zoom=0.5', url
        end

        def test_grouped_options_are_written_the_way_cloudflare_reads_them
          options = Options.normalize(
            gravity: {x: 0.5, y: '0.3'}, quality: {level: 80, slow_connection: :low},
            sharpen: {mode: :gaussian, amount: 1, sigma: 1.5}, border: {color: '#fff', width: '10p'},
            trim: {top: '10p', left: 0.2}, draw: [{url: '/logo.png', bottom: 5, right: 5, width: '50p', opacity: 0.8}]
          )

          assert_equal 'border=(color=%23fff,width=10p),' \
                       'draw=((url=/logo.png,bottom=5,right=5,width=50p,opacity=0.8)),gravity=(x=0.5,y=0.3),' \
                       'quality=(level=80,slow-connection=low),sharpen=(mode=gaussian,amount=1,sigma=1.5),' \
                       'trim=(mode=area,top=10p,left=0.2)', Options.serialize(options)
        end

        def test_unset_overlay_positions_do_not_count_as_set
          options = Options.normalize(draw: [{url: '/a%20b.png', left: 1, right: nil}])

          assert_equal 'draw=((url=/a%20b.png,left=1))', Options.serialize(options)
        end

        def test_gravity_coordinates_can_be_given_as_text
          expected = {gravity: '(x=0.5,y=0.3)'}

          assert_equal expected, Options.normalize(gravity: '(x=0.5,y=0.3)')
          assert_equal expected, Options.normalize(gravity: '0.5x0.3')
        end

        def test_overlay_urls_keep_underscores
          options = Options.normalize(draw: [{url: 'https://example.com/my_logo.png'}])

          assert_equal 'draw=((url=https://example.com/my_logo.png))', Options.serialize(options)
        end

        def test_overlay_urls_cannot_hide_separators_or_dots_behind_percent_encoding
          ['/a/%2E%2e/b.png', '/a%2Fb.png', '/a%2Cwidth.png', '/a%29.png', '/a%3D.png', '/a%00.png', '/a%zz.png',
           '/a%252e/b.png'].each do |url|
            assert_raises(InvalidOptionError, "expected #{url} to be rejected") do
              Options.normalize(draw: [{url: url}])
            end
          end
        end

        def test_invalid_overlays_are_rejected
          [
            {draw: []}, {draw: [{width: 5}]}, {draw: [{url: '/a.png', left: 1, right: 2}]},
            {draw: [{url: 'https://x.test/a.png,width=1'}]}, {draw: [{url: '/../a.png'}]},
            {draw: [{url: '//evil.example/a.png'}]}, {draw: [{url: 'https://trusted.example@evil.example/a.png'}]},
            {draw: [{url: 'https:///a.png'}]}
          ].each do |value|
            assert_raises(InvalidOptionError, "expected #{value.inspect} to be rejected") { Options.normalize(value) }
          end
        end

        def test_invalid_groups_are_rejected
          [
            {gravity: {x: 2, y: 0}}, {gravity: {x: 0.5}}, {gravity: 'nonsense1'}, {border: 'red'},
            {quality: {slow_connection: 5}}, {sharpen: {mode: :box, sigma: 1}},
            {sharpen: {mode: :gaussian, amount: 1}}, {trim: {mode: :color, top: 1}},
            {border: {}}, {trim: {}}, {trim: {mode: :area}}, {trim: {mode: :area, top: nil}}
          ].each do |value|
            assert_raises(InvalidOptionError, "expected #{value.inspect} to be rejected") { Options.normalize(value) }
          end
        end

        def test_trim_by_color_needs_no_further_settings
          assert_equal({trim: '(mode=color)'}, Options.normalize(trim: {mode: :color}))
        end

        def test_background_color_is_encoded_and_cannot_inject_options
          assert_equal({background: '%23ff00aa'}, Options.normalize(background: '#ff00aa'))
          assert_equal({background: 'rgba%28255%2C0%2C0%2C0.5%29'},
                       Options.normalize(background: 'rgba(255, 0, 0, 0.5)'))
          ['red,width=1', 'red/../x', '#ggg', 'a' * 5000].each do |value|
            assert_raises(InvalidOptionError) { Options.normalize(background: value) }
          end
        end

        def test_decimals_are_rejected_where_only_whole_numbers_make_sense
          [{dpr: 3}, {width: 1.5}, {quality: 85.5}, {blur: 1.5}, {zoom: 1.5}].each do |value|
            assert_raises(InvalidOptionError, "expected #{value.inspect} to be rejected") { Options.normalize(value) }
          end
        end

        def test_values_cannot_inject_extra_options_into_the_url
          ['320,quality=1', '320/../x', '320.5', ' 320', 320.0, true].each do |value|
            assert_raises(InvalidOptionError, "expected #{value.inspect} to be rejected") do
              Options.normalize(width: value)
            end
          end
          assert_raises(InvalidOptionError) { Options.normalize(fit: 'cover,width=1') }
        end
      end
    end
  end
end
