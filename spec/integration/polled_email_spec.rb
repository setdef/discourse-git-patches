# frozen_string_literal: true

require "openssl"
require_relative "../lib/fixture_email"
require_relative "../lib/unlike_utf8"

# A mail server that has one email for whoever asks for it over POP3.
class OneEmailServer
  attr_reader :port

  # email: the bytes of the email, with no line that starts with a period.
  def initialize(email, ssl:)
    @email = email
    tcp = TCPServer.new("127.0.0.1", 0)
    @port = tcp.addr[1]
    @server = ssl ? OpenSSL::SSL::SSLServer.new(tcp, context) : tcp
    @thread = Thread.new { serve(@server.accept) }
  end

  def stop
    @thread.join(10)
    @server.close
  end

  private

  def context
    key = OpenSSL::PKey::RSA.new(2048)
    certificate = OpenSSL::X509::Certificate.new
    certificate.public_key = key.public_key
    certificate.not_before = 1.minute.ago
    certificate.not_after = 1.hour.from_now
    certificate.sign(key, "SHA256")
    OpenSSL::SSL::SSLContext.new.tap { |context| context.add_certificate(certificate, key) }
  end

  def serve(client)
    client.write("+OK\r\n")
    while (command = client.gets)
      client.write(answer(command))
      break if command.start_with?("QUIT")
    end
  ensure
    client.close
  end

  def answer(command)
    case command
    when /\ASTAT/
      "+OK 1 #{@email.bytesize}\r\n"
    when /\ALIST/
      "+OK\r\n1 #{@email.bytesize}\r\n.\r\n"
    when /\ARETR/
      "+OK\r\n".b + @email.gsub("\n".b) { "\r\n".b } + ".\r\n".b
    else
      "+OK\r\n"
    end
  end
end

RSpec.describe "An email that Discourse polls for" do
  fab!(:category) do
    Fabricate(:category, email_in: "patches@example.com", email_in_allow_strangers: true)
  end

  before do
    enable_current_plugin
    SiteSetting.email_in = true
    Jobs.run_immediately!
  end

  # Discourse takes no email older than a week.
  def recent(fixture)
    FixtureEmail.raw(fixture).b.sub(/^Date: .*$/n) { "Date: #{1.hour.ago.rfc2822}" }
  end

  # The post that Discourse makes of the email.
  def poll(raw, ssl: true)
    server = OneEmailServer.new(raw, ssl: ssl)
    SiteSetting.pop3_polling_host = "127.0.0.1"
    SiteSetting.pop3_polling_port = server.port
    SiteSetting.pop3_polling_ssl = ssl
    SiteSetting.pop3_polling_openssl_verify = false
    Jobs::PollMailbox.new.poll_pop3
    Post.where(via_email: true).last
  ensure
    server.stop
  end

  def patch_in(post) = GitPatches::SavedPatch.of(Post.find(post.id))

  [true, false].each do |ssl|
    it "comes as it was sent, #{ssl ? "with" : "without"} SSL, so a patch in it is offered" do
      patch = patch_in(poll(recent(:sent_utf8), ssl: ssl))
      expect(patch.author.name).to eq("Zoë Example")
      expect(patch.shown_diff).to include("+Zoë — café\n")
    end

    it "has its patch offered, #{ssl ? "with" : "without"} SSL, when its diff isn't UTF-8" do
      raw = recent(:sent_latin1)
      file = GitPatches::PatchFile.new(patch_in(poll(raw, ssl: ssl))).to_s
      expect(UnlikeUTF8.same_commit?(raw, file)).to be(true)
    end
  end

  UnlikeUTF8.emails.each do |what, raw|
    it "has its patch offered, which git am makes the same commit of, when it is in #{what}" do
      file = GitPatches::PatchFile.new(patch_in(poll(raw))).to_s
      expect(UnlikeUTF8.same_commit?(raw, file)).to be(true)
      expect(file).to be_ascii_only
    end
  end
end
