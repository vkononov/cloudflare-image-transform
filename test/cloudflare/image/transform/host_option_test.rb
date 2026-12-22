require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class HostOptionTest < Minitest::Test
        def test_a_call_can_ask_for_an_absolute_url_when_no_host_is_configured
          transformer = Transformer.new

          assert_equal 'https://www.example.com/cdn-cgi/image/format=auto,width=400/a.jpg',
                       transformer.url('/a.jpg', width: 400, host: 'www.example.com')
          assert_equal '/cdn-cgi/image/format=auto,width=400/a.jpg', transformer.url('/a.jpg', width: 400)
        end

        def test_a_call_host_applies_to_every_srcset_candidate
          srcset = Transformer.new.srcset('/a.jpg', widths: [100, 200], host: 'www.example.com')

          assert_equal 'https://www.example.com/cdn-cgi/image/format=auto,width=100/a.jpg 100w, ' \
                       'https://www.example.com/cdn-cgi/image/format=auto,width=200/a.jpg 200w', srcset
        end

        def test_a_call_host_replaces_the_configured_host_and_nil_removes_it
          transformer = Transformer.new(host: 'www.example.com')

          assert_equal 'https://mail.example.com/cdn-cgi/image/format=auto,width=1/a.jpg',
                       transformer.url('/a.jpg', width: 1, host: 'mail.example.com')
          assert_equal '/cdn-cgi/image/format=auto,width=1/a.jpg', transformer.url('/a.jpg', width: 1, host: nil)
          assert_equal 'https://www.example.com/cdn-cgi/image/format=auto,width=1/a.jpg',
                       transformer.url('/a.jpg', width: 1)
        end

        def test_a_host_must_be_a_hostname
          ['https://www.example.com', 'www.example.com/path', 'www.example.com:8080', '', 5].each do |host|
            assert_raises(InvalidOptionError, "host: #{host.inspect}") { Transformer.new.url('/a.jpg', host: host) }
          end
        end

        def test_a_call_host_does_not_make_that_host_trusted
          assert_raises(OriginNotAllowedError) do
            Transformer.new.url('https://img.example.net/a.jpg', width: 1, host: 'img.example.net')
          end
        end

        def test_a_source_on_the_call_host_cannot_reach_the_reserved_path
          transformer = Transformer.new(allowed_origins: ['*'])

          assert_raises(InvalidSourceError) do
            transformer.url('https://mail.example.com/cdn-cgi/trace', host: 'mail.example.com')
          end
        end
      end
    end
  end
end
