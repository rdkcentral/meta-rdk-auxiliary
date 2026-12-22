ROOTFS_POSTPROCESS_COMMAND += ' create_version_file; '

def extract_layer_versions_from_file(d, file_path):
    import re
    # Define a regular expression pattern to match the version number
    pattern = r'([a-zA-Z0-9._-]+?)(?=-r\d+|$)'

    # Initialize a dictionary to store version numbers
    versions = {}

    bb.note("[create-version] extract: reading %s (size=%s bytes)" % (file_path, os.path.getsize(file_path)))

    # Open the file and read its contents
    with open(file_path, 'r') as file:
        for lineno, line in enumerate(file, 1):
            bb.note("[create-version] extract: line %d raw: %r" % (lineno, line))
            if '=' not in line:
                bb.note("[create-version] extract: line %d skipped, no '='" % lineno)
                continue
            # Split the line by '=' to separate the package group and version
            package_group, version_str = line.strip().split('=', 1)

            # Extract the layer name from the package group and add "_VERSION"
            prefix = d.getVar('MLPREFIX') or ""
            if prefix and package_group.startswith(prefix):
                package_group = package_group[len(prefix):]
            layer_name = package_group.split('-')[1].upper() + "_VERSION"

            # Use regex to find the version number in the version string
            match = re.search(pattern, version_str)
            bb.note("[create-version] extract: group=%r layer=%s version_str=%r match=%s" % (package_group, layer_name, version_str, match.group(1) if match else None))

            # If a match is found, extract the version number
            if match:
                version_number = match.group(1)
                versions[layer_name] = version_number

    bb.note("[create-version] extract: result %s" % versions)
    return versions

def get_ipk_feed_uris(d):
    import re
    ipk_feed_uris = d.getVar("IPK_FEED_URIS", True) or ""
    feed_dict = {}
    for line in ipk_feed_uris.split():
        feed = re.match(r"^[ \t]*([^#]+)##(\S+)[ \t]*$", line)
        if feed is not None:
            arch_name = feed.group(1)
            arch_uri = feed.group(2)
            if not arch_uri.startswith("file:"):
                feed_dict[arch_name] = arch_uri
    return feed_dict

python create_version_file() {
    version_file = os.path.join(d.getVar("IMAGE_ROOTFS", True), 'version.txt')
    image_name = d.getVar("IMAGE_NAME",True)
    distro_codename = d.getVar("DISTRO_CODENAME",True) or ""
    stamp = d.getVar("DATETIME", True)
    t = time.strptime(stamp, '%Y%m%d%H%M%S')
    build_time = time.strftime('"%Y-%m-%d %H:%M:%S"', t)
    sdk_version = d.getVar("SDKVERSION",True) or "UNKNOWN"
    oss_layer_version = d.getVar('OSS_LAYER_VERSION', True) or '0.0.0'
    build_number = d.getVar('BUILD_NUMBER', True) or '0'
    job_name = d.getVar('JOB_NAME', True) or 'Default'
    branch = d.getVar("PROJECT_BRANCH", True) or 'Develop'

    if "-" in sdk_version:
        sdk_version=sdk_version.split("-")[-1]

    layer_info_path = d.getVar("RELEASE_LAYER_VERSIONS", True)

    bb.note("[create-version] RELEASE_LAYER_VERSIONS=%s exists=%s" % (layer_info_path, bool(layer_info_path) and os.path.exists(layer_info_path)))

    if layer_info_path and os.path.exists(layer_info_path):
        with open(layer_info_path, 'r') as lf:
            bb.note("[create-version] RELEASE_LAYER_VERSIONS contents:\n%s" % lf.read())

    with open(version_file, 'w') as fw:
        fw.write('imagename:{0}\n'.format(image_name))
        fw.write('OSS_VERSION={0}\n'.format(oss_layer_version))
        if layer_info_path and os.path.exists(layer_info_path):
            layer_versions = extract_layer_versions_from_file(d, layer_info_path)
            bb.note("[create-version]  layer_versions : %s"%layer_versions)
            for layer_name, version in layer_versions.items():
                bb.note("[create-version]  layer_name version : %s %s" % (layer_name, version))
                fw.write(f"{layer_name}={version}\n")
        else:
            bb.note("!!!![create-version]  layer_info_path is missed, Layer version will not be udpated")
        fw.write('YOCTO_VERSION={0}\n'.format(distro_codename))
        fw.write('SDK_VERSION={0}\n'.format(sdk_version))
        fw.write('VERSION=99.99.15.07\n')
        fw.write('FW_CLASS=rdke\n')
        fw.write('JENKINS_JOB={0}\n'.format(job_name))
        fw.write('JENKINS_BUILD_NUMBER={0}\n'.format(build_number))
        fw.write('BRANCH={0}\n'.format(branch))
        fw.write('BUILD_TIME={0}\n'.format(build_time))
        feed_dict = get_ipk_feed_uris(d)
        for arch_name, arch_uri in feed_dict.items():
            fw.write(f"IPK_FEED_URI_{arch_name}={arch_uri}\n")
        fw.close()
}

create_version_file[vardepsexclude] += "DATETIME"
