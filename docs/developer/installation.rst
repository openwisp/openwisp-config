Developer Documentation
=======================

.. include:: ../partials/developer-docs.rst

The following diagram illustrates the role of the OpenWrt Config Agent in
the OpenWISP architecture.

.. figure:: ../images/architecture-v2-openwrt-config-agent.png
    :target: ../../_images/architecture-v2-openwrt-config-agent.png
    :align: center
    :alt: OpenWISP Architecture: OpenWISP Config Agent for OpenWrt

    **OpenWISP Architecture: highlighted OpenWISP Config Agent for
    OpenWrt**

.. important::

    For an enhanced viewing experience, open the image above in a new
    browser tab.

    Refer to :doc:`/general/architecture` for more information.

.. contents:: **Table of Contents**:
    :depth: 2
    :local:

.. _compiling_openwisp_config:

Compiling openwisp-config
-------------------------

The following procedure illustrates how to compile *openwisp-config* and
its dependencies:

.. code-block:: shell

    git clone https://github.com/openwrt/openwrt.git openwrt
    cd openwrt
    git checkout <openwrt-branch>

    # configure feeds
    echo "src-git openwisp https://github.com/openwisp/openwisp-config.git" > feeds.conf
    cat feeds.conf.default >> feeds.conf
    ./scripts/feeds update -a
    ./scripts/feeds install -a
    # any supported target and subtarget work because the package is architecture independent
    target="ath79"
    subtarget="generic"
    echo "CONFIG_TARGET_$target=y" > .config
    echo "CONFIG_TARGET_${target}_${subtarget}=y" >> .config
    echo "CONFIG_PACKAGE_openwisp-config=y" >> .config
    make defconfig
    make tools/install
    make toolchain/install
    make package/openwisp-config/compile

The compiled packages will go in ``bin/packages/*/openwisp``.

Alternatively, you can configure your build interactively with ``make
menuconfig``, in this case you will need to select *openwisp-config* by
going to ``Administration > openwisp``:

.. code-block:: shell

    git clone https://github.com/openwrt/openwrt.git openwrt
    cd openwrt
    git checkout <openwrt-branch>

    # configure feeds
    echo "src-git openwisp https://github.com/openwisp/openwisp-config.git" > feeds.conf
    cat feeds.conf.default >> feeds.conf
    ./scripts/feeds update -a
    ./scripts/feeds install -a
    make menuconfig
    # go to Administration > openwisp and select the variant you need interactively
    make -j1 V=s

Quality Assurance Checks
------------------------

We use `LuaFormatter <https://luarocks.org/modules/tammela/luaformatter>`_
and `shfmt <https://github.com/mvdan/sh#shfmt>`_ to format lua files and
shell scripts respectively.

First of all, you will need install the lua packages mentioned above, then
you can format all files with:

.. code-block::

    ./qa-format

To run quality assurance checks you can use the ``run-qa-checks`` script:

.. code-block::

    # install development dependencies and QA tools first
    sudo ./install-dev.sh
    sudo apt install shfmt
    pip install -r requirements-test.txt

    # run QA checks before committing code
    ./run-qa-checks

Run tests
---------

To run the unit tests, you must install the required dependencies first;
to do this, you can take a look at the `install-dev.sh
<https://github.com/openwisp/openwisp-config/blob/master/install-dev.sh>`_
script.

Install the Python dependencies for the test entry point:

.. code-block:: shell

    python -m pip install -r requirements-test.txt

You can run all the unit tests by launching the dedicated script:

.. code-block:: shell

    ./runtests

To run a single Lua test file, pass its path, for example:

.. code-block:: shell

    ./runtests openwisp-config/tests/test_net.lua

To run the test-entry-point checks separately:

.. code-block:: shell

    ./runtests openwisp-config/tests/test_ci_entrypoint.py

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

Calculate the checksum from the same GitHub codeload URL used by the
package:

.. code-block:: shell

    curl --fail --show-error --location --output openwisp-config.tar.gz \
      https://codeload.github.com/openwisp/openwisp-config/tar.gz/<version> &&
    sha256sum openwisp-config.tar.gz

Replace ``<version>`` with the release tag and copy the resulting checksum
to ``PKG_HASH``.

.. note::

    Update the feed's copies of OpenWrt integration files to include
    relevant changes from the release, following the `OpenWrt integration
    file requirements
    <https://github.com/openwrt/packages/blob/master/CONTRIBUTING.md#openwrt-integration-files>`_.

Commit the changes according to the `OpenWrt package contribution
guidelines
<https://github.com/openwrt/packages/blob/master/CONTRIBUTING.md>`_ and
open a pull request against the default branch of the ``openwrt/packages``
repository.
