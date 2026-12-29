// swift-tools-version:5.9
// Two make-believe phones talk through the real PHP server. Run with Server/tests/run.sh on Linux.
import PackageDescription
let package=Package(name:"e2e",dependencies:[.package(url:"https://github.com/apple/swift-crypto.git",from:"3.0.0")],
    targets:[.executableTarget(name:"e2e",dependencies:[.product(name:"Crypto",package:"swift-crypto")])])
