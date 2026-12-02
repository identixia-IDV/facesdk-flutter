Pod::Spec.new do |s|
  s.name             = 'identixia_facesdk'
  s.version          = '1.3.0-beta.1'
  s.summary          = 'Identixia Face LX 1.3.0 Flutter plugin'
  s.description      = <<-DESC
Flutter bindings for Identixia Face SDK 1.3.0 (IdentixiaFaceEngine / com.identixia.facesdk.engine).
                       DESC
  s.homepage         = 'https://identixia.com'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = { 'Identixia' => 'contact@identixia.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'identixia_facesdk/Sources/identixia_facesdk/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '15.0'
  s.swift_version     = '5.9'
  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'CLANG_ALLOW_NON_MODULAR_INCLUDES_IN_FRAMEWORK_MODULES' => 'YES',
  }
end