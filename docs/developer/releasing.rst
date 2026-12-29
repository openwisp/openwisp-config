Release Instructions
====================

Releasing to the OpenWrt Package Feed
-------------------------------------

After publishing a new OpenWISP Config release, update the package
definition in the official `OpenWrt packages feed
<https://github.com/openwrt/packages>`_.

In `admin/openwisp-config/Makefile
<https://github.com/openwrt/packages/blob/master/admin/openwisp-config/Makefile>`_:

1. Set ``PKG_VERSION`` to the new release version.
2. Reset ``PKG_RELEASE`` to ``1``.
3. Update ``PKG_HASH`` with the SHA-256 checksum of the release tarball.

Calculate the checksum from the same GitHub source archive URL used by the
package:

.. code-block:: shell

    curl --fail --show-error --location --output openwisp-config.tar.gz \
      https://codeload.github.com/openwisp/openwisp-config/tar.gz/<version> &&
    sha256sum openwisp-config.tar.gz

Replace ``<version>`` with the release tag and copy the resulting checksum
to ``PKG_HASH``.

.. note::

    Copy or update OpenWrt integration files in the feed to include
    relevant changes from the release, following the `OpenWrt integration
    file requirements
    <https://github.com/openwrt/packages/blob/master/CONTRIBUTING.md#openwrt-integration-files>`_.

Commit the changes according to the `OpenWrt package contribution
guidelines
<https://github.com/openwrt/packages/blob/master/CONTRIBUTING.md>`_ and
open a pull request against the default branch of the ``openwrt/packages``
repository.
