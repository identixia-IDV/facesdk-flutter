Pod::Spec.new do |s|
  s.name             = 'identixia_facesdk'
  s.version          = '1.3.0-beta.2'
  s.summary          = 'Identixia Face LX Flutter plugin'
  s.description      = 'Flutter bindings for Identixia Face SDK (published facesdk-ios + facesdk-android).'
  s.homepage         = 'https://github.com/identixia-IDV/facesdk-flutter'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = { 'Identixia' => 'contact@identixia.com' }
  s.source           = { :http => 'https://github.com/identixia-IDV/facesdk-flutter/archive/refs/tags/v1.3.0-beta.2.zip' }
  s.platform         = :ios, '15.0'
  s.swift_version    = '5.9'
  s.static_framework = true

  s.prepare_command = <<-CMD
    bash ios/Scripts/fetch_facesdk_ios.sh
  CMD

  s.subspec 'Engine' do |e|
    e.source_files = 'ios/Vendor/IdentixiaFaceEngine/**/*.swift'
    e.vendored_frameworks = [
      'ios/Frameworks/facefullsdk.xcframework',
      'ios/Frameworks/IxCoreFaceSDK.xcframework',
      'ios/Frameworks/IxPadPlugin.xcframework',
      'ios/Frameworks/FaceDetect.xcframework',
    ]
    e.pod_target_xcconfig = {
      'DEFINES_MODULE' => 'YES',
      'PRODUCT_MODULE_NAME' => 'IdentixiaFaceEngine',
      'BUILD_LIBRARY_FOR_DISTRIBUTION' => 'YES',
    }
  end

  s.subspec 'Plugin' do |p|
    p.source_files = 'ios/identixia_facesdk/Sources/identixia_facesdk/**/*.{swift}'
    p.dependency 'Flutter'
    p.dependency 'identixia_facesdk/Engine'
    p.pod_target_xcconfig = {
      'DEFINES_MODULE' => 'YES',
      'CLANG_ALLOW_NON_MODULAR_INCLUDES_IN_FRAMEWORK_MODULES' => 'YES',
      'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386',
    }
  end

  s.default_subspecs = 'Engine', 'Plugin'
end
