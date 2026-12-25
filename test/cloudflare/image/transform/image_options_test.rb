require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class ImageOptionsTest < Minitest::Test
        def test_images_are_served_in_the_best_format_the_browser_supports_by_default
          assert_equal '/cdn-cgi/image/format=auto/uploads/photo.jpg', Transformer.new.url('/uploads/photo.jpg')
        end

        def test_image_options_are_exactly_what_is_set
          assert_equal '/cdn-cgi/image/quality=80/a.jpg', Transformer.new(image_options: {quality: 80}).url('/a.jpg')
          assert_equal '/cdn-cgi/image/format=webp/a.jpg',
                       Transformer.new(image_options: {format: :webp}).url('/a.jpg')
          assert_equal '/a.jpg', Transformer.new(image_options: {}).url('/a.jpg')

          configuration = Configuration.new
          configuration.image_options = {quality: 80}

          assert_equal({quality: 80}, configuration.image_options)
        end

        def test_configured_options_can_be_extended_with_merge
          configuration = Configuration.new
          configuration.image_options = {
            background: '#fff', border: {color: 'rgb(0, 0, 0)', width: 1}, draw: [{url: '/logo.png'}],
            gravity: {x: 0.5, y: 0.3}, quality: {level: 80}, sharpen: {amount: 1}, trim: {top: 5}
          }
          before = Transformer.new(configuration).url('/a.jpg')
          configuration.image_options = configuration.image_options.merge(width: 320)

          assert_equal before.sub('/a.jpg', ',width=320/a.jpg'), Transformer.new(configuration).url('/a.jpg')
        end

        def test_configured_options_do_not_follow_later_changes_to_the_given_values
          configuration = Configuration.new
          logo = {url: +'/logo.png', gravity: {x: 0.5, y: 0}}
          configuration.image_options = {draw: [logo]}
          logo[:url] << '?changed'
          logo[:gravity][:x] = 1
          configuration.image_options = configuration.image_options.merge(width: 320)

          assert_equal '/cdn-cgi/image/draw=((url=/logo.png,gravity=(x=0.5,y=0))),width=320/a.jpg',
                       Transformer.new(configuration).url('/a.jpg')
        end

        def test_checked_options_cannot_be_edited_into_unchecked_ones
          options = Options.normalize(border: {width: 1}, draw: [{url: '/logo.png'}])

          assert_equal '(width=1)', Options.normalize(border: options[:border].dup << ',width=9')[:border]
          assert_raises(InvalidOptionError) { Options.normalize(border: options[:border].sub(')', '),width=9')) }
          assert_raises(InvalidOptionError) { Options.normalize(border: options[:draw]) }
        end

        def test_a_call_can_remove_a_default_option
          transformer = Transformer.new(image_options: {format: :auto, quality: 80})

          assert_equal '/cdn-cgi/image/quality=80/a.jpg', transformer.url('/a.jpg', format: nil)
        end
      end
    end
  end
end
